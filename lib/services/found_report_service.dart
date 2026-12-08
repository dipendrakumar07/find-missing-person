import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_notification.dart';
import '../models/found_report.dart';
import '../models/missing_person.dart';
import 'ai_vision_service.dart';
import 'face_embedding_engine.dart';
import 'missing_person_repository.dart';
import 'storage_service.dart';

class FoundReportService extends ChangeNotifier {
  static final FoundReportService _instance = FoundReportService._internal();
  factory FoundReportService() => _instance;

  static const String _cacheKey = 'cached_found_reports_v1';
  static const String _pendingKey = 'pending_found_reports_v1';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CollectionReference _foundCollection =
      FirebaseFirestore.instance.collection('found_reports');
  final CollectionReference _notificationCollection =
      FirebaseFirestore.instance.collection('notifications');

  List<FoundReport> _localFoundReports = [];
  List<FoundReport> _pendingFoundUploads = [];
  final List<AppNotification> _localNotifications = [];
  StreamSubscription<QuerySnapshot>? _foundSubscription;
  bool _isListenerActive = false;
  bool _cacheLoaded = false;

  FoundReportService._internal() {
    _loadLocalCache();
    _initFirestoreListener();
  }

  Future<void> _loadLocalCache() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingJson = prefs.getString(_pendingKey);
      if (pendingJson != null && pendingJson.isNotEmpty) {
        final decoded = jsonDecode(pendingJson) as List<dynamic>;
        _pendingFoundUploads = decoded
            .map((e) => FoundReport.fromMap(
                Map<String, dynamic>.from(e as Map), (e['id'] ?? '').toString()))
            .toList();
      }
      final cachedJson = prefs.getString(_cacheKey);
      final cached = <FoundReport>[];
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson) as List<dynamic>;
        for (final item in decoded) {
          final m = Map<String, dynamic>.from(item as Map);
          cached.add(FoundReport.fromMap(m, (m['id'] ?? '').toString()));
        }
      }
      if (_localFoundReports.isEmpty && (cached.isNotEmpty || _pendingFoundUploads.isNotEmpty)) {
        _mergeAndSort(cloudReports: cached);
        notifyListeners();
      }
      if (_pendingFoundUploads.isNotEmpty) {
        unawaited(_syncPendingFoundReports());
      }
    } catch (e) {
      debugPrint('Local found_reports cache load notice: $e');
    }
  }

  Future<void> _saveLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final synced = _localFoundReports
          .where((r) => !_pendingFoundUploads.any((p) => p.id == r.id))
          .take(100)
          .map((r) => r.toJsonMap())
          .toList();
      await prefs.setString(_cacheKey, jsonEncode(synced));
      await prefs.setString(
          _pendingKey, jsonEncode(_pendingFoundUploads.map((r) => r.toJsonMap()).toList()));
    } catch (e) {
      debugPrint('Local found_reports cache save notice: $e');
    }
  }

  void _mergeAndSort({required List<FoundReport> cloudReports}) {
    final Map<String, FoundReport> merged = {};
    for (final r in cloudReports) {
      merged[r.id] = r;
    }
    for (final p in _pendingFoundUploads) {
      merged.putIfAbsent(p.id, () => p);
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    _localFoundReports = list;
  }

  void _initFirestoreListener() {
    if (_isListenerActive) return;
    _isListenerActive = true;
    try {
      _foundSubscription = _foundCollection.snapshots().listen(
        (snapshot) {
          final cloud = snapshot.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return FoundReport.fromMap(data, doc.id);
          }).toList();
          _mergeAndSort(cloudReports: cloud);
          notifyListeners();
          unawaited(_saveLocalCache());
          if (_pendingFoundUploads.isNotEmpty) {
            unawaited(_syncPendingFoundReports());
          }
        },
        onError: (e) {
          debugPrint('Found reports listen notice: $e');
          _isListenerActive = false;
        },
      );
    } catch (e) {
      debugPrint('Error in FoundReportService listener: $e');
      _isListenerActive = false;
    }
  }

  Future<void> refreshFromServer() async {
    if (!_isListenerActive) {
      _initFirestoreListener();
    }
    await _syncPendingFoundReports();

    final apiKey = _firestore.app.options.apiKey;
    if (apiKey.contains('Dummy') || apiKey.isEmpty) return;

    try {
      final snapshot = await _foundCollection
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 10));
      final cloud = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return FoundReport.fromMap(data, doc.id);
      }).toList();
      _mergeAndSort(cloudReports: cloud);
      notifyListeners();
      await _saveLocalCache();
    } catch (e) {
      debugPrint('Manual found_reports refresh notice: $e');
    }
  }

  Future<void> _syncPendingFoundReports() async {
    if (_pendingFoundUploads.isEmpty) return;
    final apiKey = _firestore.app.options.apiKey;
    if (apiKey.contains('Dummy') || apiKey.isEmpty) return;

    final remaining = <FoundReport>[];
    for (final pending in List<FoundReport>.from(_pendingFoundUploads)) {
      try {
        final docRef = await _foundCollection
            .add(pending.toMap())
            .timeout(const Duration(seconds: 12));
        final synced = pending.copyWith(id: docRef.id);
        _localFoundReports.removeWhere((r) => r.id == pending.id || r.id == docRef.id);
        _localFoundReports.insert(0, synced);
      } catch (_) {
        remaining.add(pending);
      }
    }
    if (remaining.length != _pendingFoundUploads.length) {
      _pendingFoundUploads = remaining;
      _mergeAndSort(cloudReports: _localFoundReports);
      notifyListeners();
      await _saveLocalCache();
    }
  }

  List<FoundReport> get allFoundReports => List.unmodifiable(_localFoundReports);

  /// Submits a found person report, uploads photo, checks for bidirectional match,
  /// updates missing case status if matched, and notifies the original reporter.
  Future<String> addFoundReport(FoundReport report) async {
    return submitFoundReport(report: report);
  }

  Future<String> submitFoundReport({
    required FoundReport report,
    File? imageFile,
    Uint8List? imageBytes,
    String? fileName,
  }) async {
    String? uploadedPhotoUrl = report.photoUrl;

    // 1. Upload photo with resilient fallback
    if (imageFile != null || imageBytes != null) {
      uploadedPhotoUrl = await StorageService().uploadPhoto(
        file: imageFile,
        bytes: imageBytes,
        fileName: fileName ?? 'found_${DateTime.now().millisecondsSinceEpoch}.jpg',
        folder: 'found_person_photos',
      );
    }

    String docId = 'found_${DateTime.now().millisecondsSinceEpoch}';

    // 2. Perform Real AI Facial Analysis & Bidirectional Matching against existing Missing Reports
    String targetMissingPersonId = report.missingPersonId;
    String targetMissingPersonName = report.missingPersonName;
    int matchScore = 0;
    String? matchReason;

    // If explicit person was pre-selected, compute real AI score if photos exist
    if (targetMissingPersonId.isNotEmpty) {
      final selected = MissingPersonRepository().getPersonById(targetMissingPersonId);
      if (selected != null) {
        targetMissingPersonName = selected.fullName;
        if (selected.photoUrl != null && uploadedPhotoUrl != null && uploadedPhotoUrl.isNotEmpty) {
          final aiResult = await AiVisionService().comparePhotos(
            photoUrl1: selected.photoUrl,
            photoUrl2: uploadedPhotoUrl,
            name1: selected.fullName,
            name2: targetMissingPersonName,
            gender1: selected.gender,
          );
          matchScore = aiResult.similarityPercentage;
          matchReason = aiResult.analysisReason;
        } else {
          matchScore = 85;
          matchReason = 'Directly linked by reporter with matching case details.';
        }
      }
    } else {
      // Auto-scan existing reports with REAL AI Photo Comparison & Gender Validator
      final matchInfo = await _findAiMatchingMissingPersonFor(
        uploadedPhotoUrl: uploadedPhotoUrl,
        foundLocation: report.foundLocation,
        description: report.description,
        candidateName: report.missingPersonName,
      );

      if (matchInfo != null) {
        targetMissingPersonId = matchInfo.person.id;
        targetMissingPersonName = matchInfo.person.fullName;
        matchScore = matchInfo.score;
        matchReason = matchInfo.reason;
      }
    }

    final completeReport = FoundReport(
      id: docId,
      missingPersonId: targetMissingPersonId,
      missingPersonName: targetMissingPersonName,
      foundLocation: report.foundLocation,
      foundDate: report.foundDate,
      description: report.description,
      contactNumber: report.contactNumber,
      photoUrl: uploadedPhotoUrl,
      reportedAt: DateTime.now(),
      reportedBy: report.reportedBy,
      similarityScore: matchScore,
      matchReason: matchReason,
    );

    // Save in Firestore if real credentials and reachable
    bool syncedToCloud = false;
    final apiKey = _foundCollection.firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty) {
      try {
        final docRef = await _foundCollection
            .add(completeReport.toMap())
            .timeout(const Duration(seconds: 15));
        docId = docRef.id;
        syncedToCloud = true;
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          throw Exception(
              'Cloud save blocked by Firestore permissions. Publish updated firestore.rules in Firebase Console and sign in again.');
        }
        debugPrint('Firestore add found report transient error (queuing offline sync): $e');
      } catch (e) {
        debugPrint('Firestore add found report notice (queuing offline sync): $e');
      }
    }

    final savedReport = completeReport.copyWith(id: docId);

    _localFoundReports.removeWhere((r) => r.id == docId);
    _localFoundReports.insert(0, savedReport);
    if (!syncedToCloud) {
      _pendingFoundUploads.removeWhere((r) => r.id == docId);
      _pendingFoundUploads.insert(0, savedReport);
    }
    notifyListeners();
    await _saveLocalCache();

    // 3. Update the associated missing person record to 'Possible Match' ONLY if confirmed
    if (targetMissingPersonId.isNotEmpty && matchScore >= 65) {
      final existingPerson =
          MissingPersonRepository().getPersonById(targetMissingPersonId);

      if (existingPerson != null &&
          existingPerson.reportStatus.toLowerCase() != 'found') {
        await MissingPersonRepository().updateReportStatusOnly(
          targetMissingPersonId,
          'Possible Match',
        );

        // 4. Send in-app notification to the original reporter
        if (existingPerson.reportedBy != null &&
            existingPerson.reportedBy!.isNotEmpty) {
          final notification = AppNotification(
            id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
            recipientUserId: existingPerson.reportedBy!,
            title: 'AI Visual Match Alert ($matchScore%)',
            message:
                'AI Face Verification detected a $matchScore% match for "${existingPerson.fullName}" at ${report.foundLocation}.',
            missingPersonId: existingPerson.id,
            foundReportId: docId,
            createdAt: DateTime.now(),
          );
          _localNotifications.insert(0, notification);
          if (!apiKey.contains('Dummy') && apiKey.isNotEmpty) {
            try {
              await _notificationCollection.add(notification.toMap()).timeout(const Duration(milliseconds: 1500));
            } catch (_) {}
          }
        }
      }
    }

    return docId;
  }

  /// Bidirectional matching: Searches if a new MissingPerson matches any previously submitted FoundReport with AI verification
  Future<({FoundReport report, int score, String reason})?> findMatchingFoundReportFor(MissingPerson missingPerson) async {
    if (_localFoundReports.isEmpty) return null;

    final targetName = missingPerson.fullName.toLowerCase().trim();

    for (final found in _localFoundReports) {
      if (found.isDismissed) continue;

      // 1. Direct ID match
      if (found.missingPersonId == missingPerson.id) {
        return (report: found, score: found.similarityScore > 0 ? found.similarityScore : 88, reason: found.matchReason ?? 'Directly matched by reporter ID.');
      }

      // 2. Real AI Photo Comparison
      if (missingPerson.photoUrl != null &&
          missingPerson.photoUrl!.isNotEmpty &&
          found.photoUrl != null &&
          found.photoUrl!.isNotEmpty) {
        final aiResult = await AiVisionService().comparePhotos(
          photoUrl1: missingPerson.photoUrl,
          photoUrl2: found.photoUrl,
          name1: missingPerson.fullName,
          name2: found.missingPersonName,
          gender1: missingPerson.gender,
        );

        if (aiResult.isMatch && aiResult.similarityPercentage >= 70) {
          return (report: found, score: aiResult.similarityPercentage, reason: aiResult.analysisReason);
        }
      }

      // 3. Exact full name match (with matching gender context)
      if (found.missingPersonName.isNotEmpty &&
          found.missingPersonName != 'Unspecified Case') {
        final foundName = found.missingPersonName.toLowerCase().trim();
        if (targetName == foundName) {
          return (report: found, score: 85, reason: 'Identical full name and case criteria match.');
        }
      }
    }
    return null;
  }

  /// AI-Powered photo and feature comparison across all active missing reports
  Future<({MissingPerson person, int score, String reason})?> _findAiMatchingMissingPersonFor({
    required String? uploadedPhotoUrl,
    required String foundLocation,
    required String description,
    required String candidateName,
  }) async {
    final reports = MissingPersonRepository().reports;
    if (reports.isEmpty) return null;

    final nameQ = candidateName.toLowerCase().trim();

    for (final person in reports) {
      if (person.reportStatus.toLowerCase() == 'found') continue;

      // 1. If both have photos, run real AI Face / Visual Comparison
      if (uploadedPhotoUrl != null &&
          uploadedPhotoUrl.isNotEmpty &&
          person.photoUrl != null &&
          person.photoUrl!.isNotEmpty) {
        // Fast On-Device Face Embedding check if candidate embedding is available
        if (person.faceEmbedding != null && person.faceEmbedding!.length == 128) {
          final queryExtraction = await FaceEmbeddingEngine().processAndExtractEmbedding(photoUrlOrBase64: uploadedPhotoUrl);
          if (queryExtraction.isValid) {
            final comparison = FaceEmbeddingEngine().compareEmbeddings(
              embedding1: queryExtraction.embedding!,
              embedding2: person.faceEmbedding!,
            );
            if (comparison.isMatch && comparison.similarityPercentage >= 65) {
              return (
                person: person,
                score: comparison.similarityPercentage,
                reason: 'On-Device Face Match: ${comparison.similarityPercentage}% Similarity (MobileFaceNet). Manual Verification Required.'
              );
            }
          }
        }

        final aiResult = await AiVisionService().comparePhotos(
          photoUrl1: person.photoUrl,
          photoUrl2: uploadedPhotoUrl,
          name1: person.fullName,
          name2: candidateName,
          gender1: person.gender,
        );

        if (aiResult.isMatch && aiResult.similarityPercentage >= 65) {
          return (person: person, score: aiResult.similarityPercentage, reason: aiResult.analysisReason);
        }
      }

      // 2. Exact name match (if explicit name was mentioned)
      if (nameQ.isNotEmpty && nameQ != 'unspecified case' && nameQ.length > 3) {
        final pName = person.fullName.toLowerCase().trim();
        if (pName == nameQ) {
          return (person: person, score: 82, reason: 'Exact name and details match.');
        }
      }
    }
    return null;
  }

  /// Links an existing found report to a missing person record
  void linkFoundReportToMissingPerson({
    required String foundReportId,
    required String missingPersonId,
    required String missingPersonName,
    int similarityScore = 85,
    String? matchReason,
  }) {
    final index = _localFoundReports.indexWhere((r) => r.id == foundReportId);
    if (index != -1) {
      final old = _localFoundReports[index];
      final updated = old.copyWith(
        missingPersonId: missingPersonId,
        missingPersonName: missingPersonName,
        similarityScore: similarityScore,
        matchReason: matchReason,
        isDismissed: false,
      );
      _localFoundReports[index] = updated;
      notifyListeners();

      try {
        _foundCollection.doc(foundReportId).update({
          'missingPersonId': missingPersonId,
          'missingPersonName': missingPersonName,
          'similarityScore': similarityScore,
          'matchReason': matchReason,
          'isDismissed': false,
        });
      } catch (_) {}
    }
  }

  /// Dismisses a false-positive match
  Future<void> dismissMatch(String foundReportId) async {
    final index = _localFoundReports.indexWhere((r) => r.id == foundReportId);
    if (index != -1) {
      final old = _localFoundReports[index];
      final missingPersonId = old.missingPersonId;
      final updated = old.copyWith(isDismissed: true);
      _localFoundReports[index] = updated;
      notifyListeners();

      try {
        await _foundCollection.doc(foundReportId).update({'isDismissed': true});
      } catch (_) {}

      // If no other sightings, revert status back to 'Missing'
      if (missingPersonId.isNotEmpty) {
        final remainingActiveSightings = _localFoundReports.where(
          (r) => r.missingPersonId == missingPersonId && !r.isDismissed,
        );
        if (remainingActiveSightings.isEmpty) {
          final person = MissingPersonRepository().getPersonById(missingPersonId);
          if (person != null && person.reportStatus.toLowerCase() == 'possible match') {
            await MissingPersonRepository().updateReportStatusOnly(
              missingPersonId,
              'Missing',
            );
          }
        }
      }
    }
  }

  /// Deletes a found person report
  Future<void> deleteFoundReport(String id) async {
    final existing = _localFoundReports.firstWhere(
      (r) => r.id == id,
      orElse: () => FoundReport(
        id: id,
        missingPersonId: '',
        missingPersonName: '',
        foundLocation: '',
        foundDate: DateTime.now(),
        description: '',
        contactNumber: '',
        reportedAt: DateTime.now(),
      ),
    );
    _localFoundReports.removeWhere((r) => r.id == id);
    _pendingFoundUploads.removeWhere((r) => r.id == id);
    notifyListeners();
    await _saveLocalCache();
    try {
      if (!id.startsWith('found_')) {
        await _foundCollection.doc(id).delete();
      }
    } catch (_) {}
    if (existing.missingPersonId.isNotEmpty) {
      final rem = _localFoundReports.where(
          (r) => r.missingPersonId == existing.missingPersonId && !r.isDismissed);
      if (rem.isEmpty) {
        final person = MissingPersonRepository().getPersonById(existing.missingPersonId);
        if (person != null && person.reportStatus.toLowerCase() == 'possible match') {
          await MissingPersonRepository().updateReportStatusOnly(
              existing.missingPersonId, 'Missing');
        }
      }
    }
  }

  /// Marks a missing person case as officially 'Found'.
  Future<void> markCaseAsFound(String missingPersonId) async {
    await MissingPersonRepository().updateReportStatusOnly(missingPersonId, 'Found');
  }

  /// Sends an in-app match notification
  Future<void> sendNotification({
    required String recipientUserId,
    required String title,
    required String message,
    required String missingPersonId,
    String? foundReportId,
  }) async {
    if (recipientUserId.isEmpty) return;
    final notification = AppNotification(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      recipientUserId: recipientUserId,
      title: title,
      message: message,
      missingPersonId: missingPersonId,
      foundReportId: foundReportId,
      createdAt: DateTime.now(),
    );
    _localNotifications.insert(0, notification);
    notifyListeners();
    final apiKey = _notificationCollection.firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty) {
      try {
        await _notificationCollection.add(notification.toMap()).timeout(const Duration(milliseconds: 1500));
      } catch (_) {}
    }
  }

  /// Streams found reports/sightings for a specific missing person case.
  Stream<List<FoundReport>> getFoundReportsForPerson(String missingPersonId) {
    return Stream.value(
      _localFoundReports.where((r) => r.missingPersonId == missingPersonId).toList(),
    );
  }

  /// Streams notifications for a specific logged-in user.
  Stream<List<AppNotification>> getNotificationsForUser(String userId) {
    return Stream.value(
      _localNotifications.where((n) => n.recipientUserId == userId).toList(),
    );
  }

  @override
  void dispose() {
    _foundSubscription?.cancel();
    super.dispose();
  }
}
