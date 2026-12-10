import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'email_service.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        _isGuest = false;
        _guestName = null;
        _guestEmail = null;
        _guestUid = null;
        _isFirestoreAdmin = false;
        _loadCustomProfile(user.uid);
      } else {
        _cachedCustomPhotoUrl = null;
        _isFirestoreAdmin = false;
      }
      notifyListeners();
    });
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: '693676677133-0jjuik3h9dq6l6j6cf5d0639ep4h2h8i.apps.googleusercontent.com',
    scopes: ['email', 'profile'],
  );

  bool _isGuest = false;
  String? _guestName;
  String? _guestEmail;
  String? _guestUid;
  String? _cachedCustomPhotoUrl;
  bool _isFirestoreAdmin = false;

  bool _parseAdminFromMap(Map<String, dynamic> data) {
    final role = (data['role'] ?? '').toString().toLowerCase().trim();
    final isAdminFlag = data['isAdmin'] == true;
    return role == 'admin' || role == 'moderator' || isAdminFlag;
  }

  Future<void> _loadCustomProfile(String uid) async {
    try {
      // 1. Instantly load cached photo & admin flag from local storage for immediate UI sync
      final prefs = await SharedPreferences.getInstance();
      final localPhoto = prefs.getString('custom_photo_$uid');
      if (localPhoto != null && localPhoto.isNotEmpty) {
        _cachedCustomPhotoUrl = localPhoto;
      }
      final cachedAdmin = prefs.getBool('is_admin_$uid');
      if (cachedAdmin != null) {
        _isFirestoreAdmin = cachedAdmin;
      }
      notifyListeners();

      // 2. Fetch authoritative role & profile from Firestore
      final doc = await _firestore.collection('users').doc(uid).get().timeout(const Duration(seconds: 4));
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final customPhoto = (data['photoURL'] ?? '').toString().trim();
        if (customPhoto.isNotEmpty) {
          _cachedCustomPhotoUrl = customPhoto;
          await prefs.setString('custom_photo_$uid', customPhoto);
        }
        _isFirestoreAdmin = _parseAdminFromMap(data);
        await prefs.setBool('is_admin_$uid', _isFirestoreAdmin);
        notifyListeners();
      } else {
        _isFirestoreAdmin = false;
        await prefs.setBool('is_admin_$uid', false);
        notifyListeners();
      }
    } catch (_) {}
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  bool get isLoggedIn => _auth.currentUser != null || _isGuest;

  bool get isGuest => _isGuest;

  String get userDisplayName {
    if (_auth.currentUser?.displayName != null &&
        _auth.currentUser!.displayName!.trim().isNotEmpty) {
      return _auth.currentUser!.displayName!.trim();
    }
    if (_guestName != null && _guestName!.trim().isNotEmpty) {
      return _guestName!.trim();
    }
    if (_auth.currentUser?.email != null) {
      return _auth.currentUser!.email!.split('@').first;
    }
    return 'Citizen';
  }

  String get userEmail {
    return _auth.currentUser?.email ?? _guestEmail ?? '';
  }

  String get userId {
    return _auth.currentUser?.uid ?? _guestUid ?? '';
  }

  String? get userPhotoUrl => _cachedCustomPhotoUrl ?? _auth.currentUser?.photoURL;

  String? get userPhone => _auth.currentUser?.phoneNumber;

  /// Fetch user profile details from Firestore with fallback to Firebase Auth
  Future<Map<String, dynamic>> getUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) {
      return {
        'displayName': userDisplayName,
        'email': userEmail,
        'phoneNumber': '',
        'photoURL': '',
        'bio': 'Community Safety Volunteer',
        'city': '',
        'role': 'user',
      };
    }

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get().timeout(const Duration(seconds: 4));
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final customPhoto = (data['photoURL'] ?? user.photoURL ?? '').toString().trim();
        if (customPhoto.isNotEmpty) {
          _cachedCustomPhotoUrl = customPhoto;
        }
        return {
          'displayName': (data['displayName'] ?? user.displayName ?? '').toString().trim().isNotEmpty
              ? (data['displayName'] ?? user.displayName).toString()
              : userDisplayName,
          'email': (data['email'] ?? user.email ?? '').toString(),
          'phoneNumber': (data['phoneNumber'] ?? user.phoneNumber ?? '').toString(),
          'photoURL': customPhoto,
          'bio': (data['bio'] ?? 'Community Safety Volunteer · Helping locate lost loved ones').toString(),
          'city': (data['city'] ?? '').toString(),
          'role': (data['role'] ?? 'user').toString(),
          'hideEmail': data['hideEmail'] ?? true,
          'showPhone': data['showPhone'] ?? true,
          'showCity': data['showCity'] ?? true,
        };
      }
    } catch (e) {
      debugPrint('Error getting user profile from Firestore: $e');
    }

    return {
      'displayName': userDisplayName,
      'email': user.email ?? '',
      'phoneNumber': user.phoneNumber ?? '',
      'photoURL': user.photoURL ?? '',
      'bio': 'Community Safety Volunteer · Helping locate lost loved ones',
      'city': '',
      'role': 'user',
      'hideEmail': true,
      'showPhone': true,
      'showCity': true,
    };
  }

  /// Update user profile both in FirebaseAuth and Cloud Firestore
  Future<void> updateUserProfile({
    required String displayName,
    String? phoneNumber,
    String? photoURL,
    String? bio,
    String? city,
    bool? hideEmail,
    bool? showPhone,
    bool? showCity,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    // 1. Update Firebase Auth user
    try {
      if (displayName.trim().isNotEmpty) {
        await user.updateDisplayName(displayName.trim()).timeout(const Duration(seconds: 4));
      }
      if (photoURL != null && photoURL.trim().isNotEmpty) {
        await user.updatePhotoURL(photoURL.trim()).timeout(const Duration(seconds: 4));
      }
    } catch (e) {
      debugPrint('FirebaseAuth update notice: $e');
    }

    // 2. Update Cloud Firestore user document
    try {
      final updateData = <String, dynamic>{
        'displayName': displayName.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber.trim();
      if (photoURL != null && photoURL.trim().isNotEmpty) {
        final cleanPhoto = photoURL.trim();
        updateData['photoURL'] = cleanPhoto;
        updateData['hasCustomPhoto'] = true;
        _cachedCustomPhotoUrl = cleanPhoto;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('custom_photo_${user.uid}', cleanPhoto);
          await prefs.setBool('has_custom_photo_${user.uid}', true);
        } catch (_) {}
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('custom_name_${user.uid}', displayName.trim());
      } catch (_) {}
      if (bio != null) updateData['bio'] = bio.trim();
      if (city != null) updateData['city'] = city.trim();
      if (hideEmail != null) updateData['hideEmail'] = hideEmail;
      if (showPhone != null) updateData['showPhone'] = showPhone;
      if (showCity != null) updateData['showCity'] = showCity;

      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(updateData, SetOptions(merge: true))
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Firestore update notice: $e');
    }

    notifyListeners();
  }

  /// Check if the currently logged-in user is a verified Admin (authoritative Firestore RBAC only).
  bool get isCurrentAdmin {
    if (_isGuest) return false;
    if (_auth.currentUser == null) return false;
    return _isFirestoreAdmin;
  }

  /// Async check for admin status with live Firestore role validation.
  Future<bool> checkIsAdmin() async {
    if (_isGuest) return false;
    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        final resolved = _parseAdminFromMap(doc.data()!);
        if (_isFirestoreAdmin != resolved) {
          _isFirestoreAdmin = resolved;
          notifyListeners();
        }
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('is_admin_${user.uid}', resolved);
        } catch (_) {}
        return resolved;
      }
      _isFirestoreAdmin = false;
      notifyListeners();
      return false;
    } catch (_) {
      return _isFirestoreAdmin;
    }
  }

  /// Sign In with Google (Real Native on Android / Popup on Web)
  Future<UserCredential?> signInWithGoogle() async {
    try {
      UserCredential userCredential;

      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        userCredential = await _auth
            .signInWithPopup(googleProvider)
            .timeout(const Duration(seconds: 25));
      } else {
        // Native Android Google Sign-In dialog
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn().timeout(
          const Duration(seconds: 40),
          onTimeout: () => throw 'Google Sign-In timed out. Please try again.',
        );
        if (googleUser == null) {
          // User backed out / canceled the dialog
          return null;
        }

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication.timeout(
          const Duration(seconds: 15),
          onTimeout: () => throw 'Google authentication token timed out. Please try again.',
        );
        final OAuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        userCredential = await _auth
            .signInWithCredential(credential)
            .timeout(const Duration(seconds: 20), onTimeout: () {
              throw 'Firebase authentication timed out. Please check your internet connection.';
            });
      }

      if (userCredential.user != null) {
        _isGuest = false;
        notifyListeners();
        // Asynchronously save to Firestore in background without blocking login
        _saveUserToFirestore(userCredential.user!, 'google');
      }

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      debugPrint('Google Sign-In error: $e');
      throw 'Google Sign-In failed: ${e.toString()}';
    }
  }

  /// Sign in with Email and Password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth
          .signInWithEmailAndPassword(
            email: email.trim(),
            password: password.trim(),
          )
          .timeout(const Duration(seconds: 15), onTimeout: () {
            throw 'Login timed out. Please check your internet connection.';
          });

      _isGuest = false;
      notifyListeners();
      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Login failed: ${e.toString()}';
    }
  }

  /// Register / Sign Up with Email and Password
  Future<UserCredential> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
    String? phoneNumber,
    String role = 'user',
  }) async {
    try {
      final credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password.trim(),
          )
          .timeout(const Duration(seconds: 15), onTimeout: () {
            throw 'Registration timed out. Please check your internet connection.';
          });

      if (displayName != null && displayName.trim().isNotEmpty) {
        try {
          await credential.user
              ?.updateDisplayName(displayName.trim())
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
      }

      // Unblock and notify immediately! All new sign-ups always start as standard 'user'.
      _isGuest = false;
      _isFirestoreAdmin = false;
      notifyListeners();

      // Save user profile asynchronously to Firestore with timeout
      if (credential.user != null) {
        _saveUserToFirestore(
          credential.user!,
          'password',
          extraData: {
            'displayName': displayName?.trim() ?? '',
            'phoneNumber': phoneNumber?.trim() ?? '',
            'role': 'user',
            'isAdmin': false,
          },
        );
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Registration failed: ${e.toString()}';
    }
  }

  /// Helper to save user document to Firestore with safe timeout
  Future<void> _saveUserToFirestore(
    User user,
    String provider, {
    Map<String, dynamic>? extraData,
  }) async {
    try {
      final docRef = _firestore.collection('users').doc(user.uid);
      String effectivePhotoUrl = user.photoURL ?? '';
      String effectiveDisplayName = user.displayName ?? '';
      bool hasCustomPhoto = false;

      // 1. Check local SharedPreferences cache
      try {
        final prefs = await SharedPreferences.getInstance();
        final localPhoto = prefs.getString('custom_photo_${user.uid}');
        if (localPhoto != null && localPhoto.isNotEmpty) {
          effectivePhotoUrl = localPhoto;
          hasCustomPhoto = true;
        }
        final localName = prefs.getString('custom_name_${user.uid}');
        if (localName != null && localName.isNotEmpty) {
          effectiveDisplayName = localName;
        }
      } catch (_) {}

      // 2. Check if existing document already has custom profile data
      bool docExists = false;
      try {
        final existingDoc = await docRef.get().timeout(const Duration(seconds: 4));
        if (existingDoc.exists && existingDoc.data() != null) {
          docExists = true;
          final existingData = existingDoc.data()!;
          final savedPhoto = (existingData['photoURL'] ?? '').toString().trim();
          final savedName = (existingData['displayName'] ?? '').toString().trim();
          hasCustomPhoto = (existingData['hasCustomPhoto'] as bool?) ?? hasCustomPhoto;

          // If the user previously uploaded a custom photo, preserve it permanently!
          // NEVER overwrite with Google account's default avatar!
          if (hasCustomPhoto || (savedPhoto.isNotEmpty && !savedPhoto.contains('googleusercontent.com'))) {
            effectivePhotoUrl = savedPhoto;
            hasCustomPhoto = true;
          }

          if (savedName.isNotEmpty) {
            effectiveDisplayName = savedName;
          }

          _isFirestoreAdmin = _parseAdminFromMap(existingData);
          notifyListeners();
        }
      } catch (_) {}

      _cachedCustomPhotoUrl = effectivePhotoUrl.isNotEmpty ? effectivePhotoUrl : null;

      // Persist to SharedPreferences so it's instantly restored on next launch
      if (effectivePhotoUrl.isNotEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('custom_photo_${user.uid}', effectivePhotoUrl);
          await prefs.setBool('has_custom_photo_${user.uid}', true);
        } catch (_) {}
      }

      // Only assign default role='user' on initial creation; never overwrite an admin's existing role on login!
      final data = <String, dynamic>{
        'email': user.email ?? '',
        'displayName': effectiveDisplayName.isNotEmpty ? effectiveDisplayName : (user.displayName ?? 'Citizen'),
        'phoneNumber': user.phoneNumber ?? '',
        'photoURL': effectivePhotoUrl,
        'hasCustomPhoto': hasCustomPhoto,
        'authProvider': provider,
        'lastLoginAt': FieldValue.serverTimestamp(),
        ...?extraData,
      };

      if (!docExists) {
        data['role'] = extraData?['role'] ?? 'user';
        data['isAdmin'] = extraData?['isAdmin'] ?? false;
        data['createdAt'] = FieldValue.serverTimestamp();
      } else {
        data.remove('role');
        data.remove('isAdmin');
      }

      await docRef
          .set(data, SetOptions(merge: true))
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Warning: Could not save user to Firestore: $e');
    }
  }

  /// Guest / Skip login for viewing public posts only
  Future<void> signInAsGuest({String? name, String? email}) async {
    _isGuest = true;
    _guestName = (name != null && name.trim().isNotEmpty) ? name.trim() : 'Guest Citizen';
    _guestEmail = email;
    _guestUid = 'guest_${DateTime.now().millisecondsSinceEpoch}';
    notifyListeners();
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      if (!kIsWeb) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
      }
    } catch (_) {}
    _isGuest = false;
    _guestName = null;
    _guestEmail = null;
    _guestUid = null;
    _cachedCustomPhotoUrl = null;
    _isFirestoreAdmin = false;
    notifyListeners();
  }

  /// Clean, human-readable error messages for authentication
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email. Please register first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials or register.';
      case 'email-already-in-use':
        return 'An account already exists with this email. Please log in.';
      case 'invalid-email':
        return 'The email address format is not valid.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with the same email but different sign-in credentials.';
      default:
        return e.message ?? 'Authentication error occurred. Please try again.';
    }
  }

  /// Find user account and send password reset email/link.
  /// Strictly checks if account exists first.
  /// If NOT found: returns error and does NOT send anything.
  Future<Map<String, dynamic>> sendPasswordReset({required String emailOrPhone}) async {
    final input = emailOrPhone.trim();
    if (input.isEmpty) {
      return {'success': false, 'message': 'Please enter your email address or mobile number.'};
    }

    final isEmail = input.contains('@');
    String targetEmail = input.toLowerCase();

    // 1. Search in Cloud Firestore 'users' collection
    try {
      QuerySnapshot userSnapshot;
      if (isEmail) {
        userSnapshot = await _firestore
            .collection('users')
            .where('email', isEqualTo: targetEmail)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 5));

        // Fallback check: exact input case
        if (userSnapshot.docs.isEmpty && input != targetEmail) {
          userSnapshot = await _firestore
              .collection('users')
              .where('email', isEqualTo: input)
              .limit(1)
              .get()
              .timeout(const Duration(seconds: 5));
        }
      } else {
        // Search by phone number
        final cleanPhone = input.replaceAll(RegExp(r'[^0-9]'), '');
        userSnapshot = await _firestore
            .collection('users')
            .where('phoneNumber', isEqualTo: cleanPhone)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 5));
      }

      // Check if user was found in Firestore
      if (userSnapshot.docs.isEmpty) {
        // Also check Firebase Auth directly
        if (isEmail) {
          try {
            final methods = await _auth.fetchSignInMethodsForEmail(targetEmail);
            if (methods.isEmpty) {
              return {
                'success': false,
                'message': 'No account found with this email. Please check your email or create a new account.',
              };
            }
          } catch (e) {
            return {
              'success': false,
              'message': 'No account found with this email. Please check your email or create a new account.',
            };
          }
        } else {
          return {
            'success': false,
            'message': 'No account found with this mobile number. Please check the number and try again.',
          };
        }
      }

      // User exists!
      Map<String, dynamic>? userData;
      if (userSnapshot.docs.isNotEmpty) {
        userData = userSnapshot.docs.first.data() as Map<String, dynamic>?;
        if (userData != null && userData['email'] != null && userData['email'].toString().isNotEmpty) {
          targetEmail = userData['email'].toString().trim().toLowerCase();
        }
      }

      // Check if this is a Google Sign-In account
      final provider = userData?['authProvider']?.toString().toLowerCase() ?? '';
      if (provider.contains('google')) {
        return {
          'success': false,
          'isGoogle': true,
          'message': 'This account is registered with Google Sign-In. Password reset is not needed. You can log in directly using "Continue with Google".',
        };
      }

      // 2. Dispatch official Firebase Password Reset link
      await _auth.sendPasswordResetEmail(email: targetEmail).timeout(const Duration(seconds: 10));

      // 3. Dispatch Gmail SMTP notification
      try {
        await EmailService().sendPasswordResetNotification(
          recipientEmail: targetEmail,
          displayName: userData?['displayName'],
        );
      } catch (_) {}

      return {
        'success': true,
        'email': targetEmail,
        'message': 'Password reset link sent! Please check your email ($targetEmail) and follow the link to reset your password.',
      };
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        return {
          'success': false,
          'message': 'No account found with this email. Please check your email or create a new account.',
        };
      } else if (e.code == 'invalid-email') {
        return {
          'success': false,
          'message': 'Please enter a valid email address.',
        };
      }
      return {
        'success': false,
        'message': 'Password reset request failed: ${e.message}',
      };
    } catch (e) {
      debugPrint('Password reset error: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Check if an email address is already registered in FindMissingPerson.
  /// Checks both Cloud Firestore users and Firebase Auth.
  Future<bool> isEmailAlreadyRegistered(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return false;

    // 1. Check Cloud Firestore 'users' collection
    try {
      final querySnapshot = await _firestore
          .collection('users')
          .where('email', isEqualTo: cleanEmail)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 4));

      if (querySnapshot.docs.isNotEmpty) {
        return true;
      }

      // Check original case if different
      if (cleanEmail != email.trim()) {
        final queryOriginal = await _firestore
            .collection('users')
            .where('email', isEqualTo: email.trim())
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 4));

        if (queryOriginal.docs.isNotEmpty) {
          return true;
        }
      }
    } catch (e) {
      debugPrint('Firestore email check notice: $e');
    }

    // 2. Check Firebase Authentication sign-in methods
    try {
      final methods = await _auth
          .fetchSignInMethodsForEmail(cleanEmail)
          .timeout(const Duration(seconds: 4));
      if (methods.isNotEmpty) {
        return true;
      }
    } catch (e) {
      debugPrint('Auth email check notice: $e');
    }

    return false;
  }
}
