import 'dart:convert';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final FirebaseStorage _storage = FirebaseStorage.instance;
  static bool _storageUnavailable = false;

  /// Uploads a photo to Firebase Storage and returns the public download URL.
  /// If Firebase Storage is unavailable or unconfigured, converts to a resilient Base64 Data URI
  /// so photos are stored cleanly in Firestore without stalling submission timeouts.
  Future<String> uploadPhoto({
    File? file,
    Uint8List? bytes,
    required String fileName,
    String folder = 'missing_persons_photos',
  }) async {
    Uint8List? imageBytes = bytes;
    if (imageBytes == null && file != null && !kIsWeb) {
      try {
        if (await file.exists()) {
          imageBytes = await file.readAsBytes();
        }
      } catch (e) {
        debugPrint('Error reading photo file bytes: $e');
      }
    }

    if (imageBytes == null || imageBytes.isEmpty) {
      return '';
    }

    final base64String = base64Encode(imageBytes);
    final dataUri = 'data:image/jpeg;base64,$base64String';

    final apiKey = _storage.app.options.apiKey;
    if (!_storageUnavailable && !apiKey.contains('Dummy') && apiKey.isNotEmpty) {
      try {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        final ref = _storage.ref().child('$folder/${timestamp}_$cleanName');

        final metadata = SettableMetadata(
          contentType: 'image/jpeg',
          customMetadata: {'uploadedAt': DateTime.now().toIso8601String()},
        );

        final uploadTask = ref.putData(imageBytes, metadata);
        final snapshot = await uploadTask.timeout(const Duration(seconds: 4));
        final downloadUrl = await snapshot.ref.getDownloadURL().timeout(const Duration(seconds: 3));
        if (downloadUrl.isNotEmpty) {
          return downloadUrl;
        }
      } catch (e) {
        // Avoid repeated 10-second hangs on Spark plans where Storage is disabled.
        _storageUnavailable = true;
        debugPrint('Firebase Storage unavailable ($e) -> Using Base64 cloud storage');
      }
    }

    return dataUri;
  }
}
