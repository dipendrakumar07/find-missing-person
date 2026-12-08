import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/missing_person.dart';
import 'auth_service.dart';
import 'community_alert_service.dart';
import 'face_embedding_engine.dart';
import 'found_report_service.dart';

class MissingPersonRepository extends ChangeNotifier {
  static final MissingPersonRepository _instance =
      MissingPersonRepository._internal();

  factory MissingPersonRepository() => _instance;

  static const String _cacheKey = 'cached_missing_persons_v1';
  static const String _pendingKey = 'pending_missing_persons_v1';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CollectionReference _collection =
      FirebaseFirestore.instance.collection('missing_persons');

  StreamSubscription<QuerySnapshot>? _subscription;
  List<MissingPerson> _reports = [];
  List<MissingPerson> _pendingUploads = [];
  bool _isInitialized = false;
  bool _cacheLoaded = false;

  MissingPersonRepository._internal() {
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
        _pendingUploads = decoded
            .map((e) => MissingPerson.fromMap(
                Map<String, dynamic>.from(e as Map), (e['id'] ?? '').toString()))
            .toList();
      }

      final cachedJson = prefs.getString(_cacheKey);
      final List<MissingPerson> cached = [];
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final decoded = jsonDecode(cachedJson) as List<dynamic>;
        for (final item in decoded) {
          final m = Map<String, dynamic>.from(item as Map);
          cached.add(MissingPerson.fromMap(m, (m['id'] ?? '').toString()));
        }
      }

      if (_reports.isEmpty && (cached.isNotEmpty || _pendingUploads.isNotEmpty)) {
        _mergeAndSortReports(cloudReports: cached);
        notifyListeners();
      }

      if (_pendingUploads.isNotEmpty) {
        unawaited(_syncPendingReports());
      }
    } catch (e) {
      debugPrint('Local missing_persons cache load notice: $e');
    }
  }

  Future<void> _saveLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Persist metadata + compact images cleanly to keep SharedPreferences responsive
      final serializable = _reports
          .where((r) => !_pendingUploads.any((p) => p.id == r.id))
          .take(100)
          .map((r) => _trimHeavyReporterAvatar(r).toJsonMap())
          .toList();
      await prefs.setString(_cacheKey, jsonEncode(serializable));

      final pendingList =
          _pendingUploads.map((r) => _trimHeavyReporterAvatar(r).toJsonMap()).toList();
      await prefs.setString(_pendingKey, jsonEncode(pendingList));
    } catch (e) {
      debugPrint('Local missing_persons cache save notice: $e');
    }
  }

  MissingPerson _trimHeavyReporterAvatar(MissingPerson r) {
    final repPhoto = r.reporterPhoto;
    if (repPhoto != null &&
        repPhoto.startsWith('data:image') &&
        repPhoto.length > 80000) {
      return r.copyWith(reporterPhoto: '');
    }
    return r;
  }

  void _mergeAndSortReports({required List<MissingPerson> cloudReports}) {
    final Map<String, MissingPerson> merged = {};
    for (final r in cloudReports) {
      merged[r.id] = r;
    }
    for (final p in _pendingUploads) {
      merged.putIfAbsent(p.id, () => p);
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.reportDate.compareTo(a.reportDate));
    _reports = list;
  }

  void _initFirestoreListener() {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      // Listen to full collection without orderBy exclusion so legacy or cross-client docs all arrive.
      _subscription = _collection.snapshots().listen(
        (snapshot) {
          final cloud = snapshot.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return MissingPerson.fromMap(data, doc.id);
          }).toList();
          _mergeAndSortReports(cloudReports: cloud);
          notifyListeners();
          unawaited(_saveLocalCache());
          if (_pendingUploads.isNotEmpty) {
            unawaited(_syncPendingReports());
          }
        },
        onError: (error) {
          debugPrint('Firestore listen notice: $error');
          _isInitialized = false;
        },
      );
    } catch (e) {
      debugPrint('Error initializing Firestore listener: $e');
      _isInitialized = false;
    }
  }

  /// Forces a fresh cloud fetch from Firestore server and re-attaches listener if needed.
  Future<void> refreshFromServer() async {
    if (!_isInitialized) {
      _initFirestoreListener();
    }
    await _syncPendingReports();

    final apiKey = _firestore.app.options.apiKey;
    if (apiKey.contains('Dummy') || apiKey.isEmpty) return;

    try {
      final snapshot = await _collection
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 10));
      final cloud = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return MissingPerson.fromMap(data, doc.id);
      }).toList();
      _mergeAndSortReports(cloudReports: cloud);
      notifyListeners();
      await _saveLocalCache();
    } catch (e) {
      debugPrint('Manual Firestore refresh notice: $e');
    }
  }

  Future<void> _syncPendingReports() async {
    if (_pendingUploads.isEmpty) return;
    final apiKey = _firestore.app.options.apiKey;
    if (apiKey.contains('Dummy') || apiKey.isEmpty) return;

    final remaining = <MissingPerson>[];
    for (final pending in List<MissingPerson>.from(_pendingUploads)) {
      try {
        final clean = _trimHeavyReporterAvatar(pending);
        final docRef = await _collection
            .add(clean.toMap())
            .timeout(const Duration(seconds: 12));
        final synced = clean.copyWith(id: docRef.id);
        _reports.removeWhere((r) => r.id == pending.id || r.id == docRef.id);
        _reports.insert(0, synced);
      } catch (e) {
        remaining.add(pending);
      }
    }
    if (remaining.length != _pendingUploads.length) {
      _pendingUploads = remaining;
      _mergeAndSortReports(cloudReports: _reports);
      notifyListeners();
      await _saveLocalCache();
    }
  }

  List<MissingPerson> get reports => List.unmodifiable(_reports);

  int get count => _reports.length;

  int get pendingCount =>
      _reports.where((r) => r.verificationStatus.toLowerCase() == 'pending').length;

  int get verifiedCount => _reports.where((r) => r.isVerified).length;

  int get approvedCount =>
      _reports.where((r) => r.verificationStatus.toLowerCase() == 'approved').length;

  int get rejectedCount => _reports.where((r) => r.isRejected).length;

  int get foundCount =>
      _reports.where((r) => r.reportStatus.toLowerCase() == 'found').length;

  Stream<List<MissingPerson>> get reportsStream {
    return _collection.snapshots().map((snapshot) {
      final cloud = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return MissingPerson.fromMap(data, doc.id);
      }).toList();
      cloud.sort((a, b) => b.reportDate.compareTo(a.reportDate));
      return cloud;
    }).handleError((e) {
      debugPrint('Stream fallback to local reports: $e');
      return _reports;
    });
  }

  MissingPerson? getPersonById(String id) {
    try {
      return _reports.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Adds a missing person report with automated bidirectional matching and guaranteed persistence.
  Future<String> addReport(MissingPerson report) async {
    String docId = 'doc_${DateTime.now().millisecondsSinceEpoch}';

    List<double>? embedding = report.faceEmbedding;
    if (embedding == null && report.photoUrl != null && report.photoUrl!.isNotEmpty) {
      try {
        final extraction = await FaceEmbeddingEngine().processAndExtractEmbedding(
          photoUrlOrBase64: report.photoUrl,
        );
        if (extraction.isValid) {
          embedding = extraction.embedding;
        }
      } catch (e) {
        debugPrint('Face embedding extraction notice during addReport: $e');
      }
    }

    final matchResult = await FoundReportService().findMatchingFoundReportFor(report);
    final initialStatus =
        (matchResult != null && report.reportStatus.toLowerCase() != 'found')
            ? 'Possible Match'
            : report.reportStatus;

    final preparedReport = _trimHeavyReporterAvatar(
      report.copyWith(
        reportStatus: initialStatus,
        faceEmbedding: embedding,
      ),
    );

    final isDuplicate = _reports.any((r) =>
        r.fullName.toLowerCase().trim() == report.fullName.toLowerCase().trim() &&
        r.contactNumber.trim() == report.contactNumber.trim() &&
        r.reportedBy == report.reportedBy &&
        DateTime.now().difference(r.reportDate).inSeconds.abs() < 12);
    if (isDuplicate) {
      final existing = _reports.firstWhere((r) =>
          r.fullName.toLowerCase().trim() == report.fullName.toLowerCase().trim() &&
          r.reportedBy == report.reportedBy);
      return existing.id;
    }

    bool syncedToCloud = false;
    final apiKey = _firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty) {
      try {
        final docRef = await _collection
            .add(preparedReport.toMap())
            .timeout(const Duration(seconds: 15));
        docId = docRef.id;
        syncedToCloud = true;
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          throw Exception(
              'Cloud save blocked by Firestore permissions. Publish updated firestore.rules in Firebase Console and sign in again.');
        }
        if (e.code == 'invalid-argument') {
          // Retry once without inline embedding/avatar in case image Base64 was near 1 MiB
          try {
            final lean = preparedReport.copyWith(reporterPhoto: '', faceEmbedding: null);
            final docRef = await _collection
                .add(lean.toMap())
                .timeout(const Duration(seconds: 15));
            docId = docRef.id;
            syncedToCloud = true;
          } catch (retryErr) {
            throw Exception(
                'Photo is too large for cloud database. Please pick a smaller or compressed photo. ($retryErr)');
          }
        } else {
          debugPrint('Firestore transient error (queuing offline sync): $e');
        }
      } catch (e) {
        debugPrint('Firestore network/timeout notice (queuing offline sync): $e');
      }
    }

    final createdReport = preparedReport.copyWith(id: docId);
    _reports.removeWhere((r) => r.id == docId);
    _reports.insert(0, createdReport);
    if (!syncedToCloud) {
      _pendingUploads.removeWhere((r) => r.id == docId);
      _pendingUploads.insert(0, createdReport);
    }
    notifyListeners();
    await _saveLocalCache();

    if (matchResult != null) {
      FoundReportService().linkFoundReportToMissingPerson(
        foundReportId: matchResult.report.id,
        missingPersonId: docId,
        missingPersonName: report.fullName,
        similarityScore: matchResult.score,
        matchReason: matchResult.reason,
      );

      if (report.reportedBy != null && report.reportedBy!.isNotEmpty) {
        FoundReportService().sendNotification(
          recipientUserId: report.reportedBy!,
          title: 'AI Visual Match Alert (${matchResult.score}%)',
          message:
              'A previously reported sighting at "${matchResult.report.foundLocation}" matched your missing report with ${matchResult.score}% similarity.',
          missingPersonId: docId,
          foundReportId: matchResult.report.id,
        );
      }
    }

    return docId;
  }

  Future<void> updateReport(MissingPerson report) async {
    final clean = _trimHeavyReporterAvatar(report);
    final apiKey = _firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty && !report.id.startsWith('doc_')) {
      try {
        await _collection
            .doc(report.id)
            .set(clean.toMap(), SetOptions(merge: true))
            .timeout(const Duration(seconds: 12));
      } catch (e) {
        debugPrint('Firestore update notice: $e');
      }
    }

    final index = _reports.indexWhere((r) => r.id == report.id);
    if (index != -1) {
      _reports[index] = clean;
    } else {
      _reports.insert(0, clean);
    }
    notifyListeners();
    await _saveLocalCache();

    if (report.reportStatus.toLowerCase() == 'found') {
      CommunityAlertService().broadcastFoundAlert(clean);
    }
  }

  /// Updates only the case lifecycle status cleanly without touching heavy media fields.
  Future<void> updateReportStatusOnly(String id, String reportStatus) async {
    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports[index] = _reports[index].copyWith(reportStatus: reportStatus);
      notifyListeners();
      await _saveLocalCache();
    }

    final apiKey = _firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty && !id.startsWith('doc_')) {
      try {
        await _collection
            .doc(id)
            .update({'reportStatus': reportStatus})
            .timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('Firestore status-only update notice: $e');
      }
    }

    if (reportStatus.toLowerCase() == 'found') {
      final person = getPersonById(id);
      if (person != null) {
        CommunityAlertService().broadcastFoundAlert(person);
      }
    }
  }

  /// Update just the photo URL for a missing person report permanently
  Future<void> updatePhoto(String id, String photoUrl) async {
    final apiKey = _firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty && !id.startsWith('doc_')) {
      try {
        await _collection
            .doc(id)
            .set({'photoUrl': photoUrl}, SetOptions(merge: true))
            .timeout(const Duration(seconds: 12));
      } catch (e) {
        debugPrint('Firestore photo update notice: $e');
      }
    }

    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports[index] = _reports[index].copyWith(photoUrl: photoUrl);
      notifyListeners();
      await _saveLocalCache();
    }
  }

  Future<void> updateVerificationStatus(
    String id,
    String verificationStatus, {
    String? rejectionReason,
    String? verifiedBy,
  }) async {
    final updates = <String, dynamic>{
      'verificationStatus': verificationStatus,
    };

    if (rejectionReason != null) updates['rejectionReason'] = rejectionReason;
    if (verifiedBy != null) updates['verifiedBy'] = verifiedBy;

    final apiKey = _firestore.app.options.apiKey;
    if (!apiKey.contains('Dummy') && apiKey.isNotEmpty && !id.startsWith('doc_')) {
      try {
        await _collection.doc(id).update(updates).timeout(const Duration(seconds: 8));
      } catch (_) {}
    }

    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports[index] = _reports[index].copyWith(
        verificationStatus: verificationStatus,
        rejectionReason: rejectionReason,
        verifiedBy: verifiedBy,
      );
      notifyListeners();
      await _saveLocalCache();
    }
  }

  Future<void> updateStatus(String id, PersonStatus status) async {
    final statusStr = status == PersonStatus.found
        ? 'Found'
        : status == PersonStatus.possibleMatch
            ? 'Possible Match'
            : 'Missing';
    await updateReportStatusOnly(id, statusStr);
  }

  void toggleBookmark(String id) {
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    final existing = getPersonById(id);
    final currentUserId = AuthService().userId;
    final isOwner = existing != null &&
        (existing.reportedBy == currentUserId || AuthService().isCurrentAdmin);
    if (existing != null && !isOwner) {
      debugPrint('Unauthorized delete attempt blocked for report: $id');
      return;
    }

    try {
      if (!id.startsWith('doc_')) {
        await _collection.doc(id).delete();
      }
    } catch (_) {}
    _reports.removeWhere((r) => r.id == id);
    _pendingUploads.removeWhere((r) => r.id == id);
    notifyListeners();
    await _saveLocalCache();
  }

  List<MissingPerson> search(String query) {
    if (query.trim().isEmpty) return reports;
    final q = query.toLowerCase().trim();
    return _reports.where((person) {
      return person.fullName.toLowerCase().contains(q) ||
          person.lastSeenLocation.toLowerCase().contains(q) ||
          person.contactNumber.contains(q) ||
          person.description.toLowerCase().contains(q);
    }).toList();
  }

  List<MissingPerson> searchAndFilter({
    String? query,
    String? category,
    String? gender,
    PersonStatus? status,
    double? minAge,
    double? maxAge,
  }) {
    var list = _reports;

    if (query != null && query.trim().isNotEmpty) {
      final q = query.toLowerCase().trim();
      list = list.where((p) {
        return p.fullName.toLowerCase().contains(q) ||
            p.lastSeenLocation.toLowerCase().contains(q) ||
            p.contactNumber.contains(q) ||
            p.description.toLowerCase().contains(q);
      }).toList();
    }

    if (category != null && category != 'All') {
      switch (category.toLowerCase()) {
        case 'urgent alert':
          list = list.where((p) => p.isUrgent).toList();
          break;
        case 'children':
          list = list.where((p) => p.age < 18).toList();
          break;
        case 'adults':
          list = list.where((p) => p.age >= 18 && p.age < 60).toList();
          break;
        case 'seniors':
          list = list.where((p) => p.age >= 60).toList();
          break;
        case 'resolved':
          list = list.where((p) => p.reportStatus.toLowerCase() == 'found').toList();
          break;
        case 'verified':
          list = list.where((p) => p.isVerified).toList();
          break;
        case 'bookmarked':
          list = list.where((p) => p.isBookmarked).toList();
          break;
      }
    }

    if (gender != null && gender.isNotEmpty && gender != 'All') {
      list = list.where((p) => p.gender.toLowerCase() == gender.toLowerCase()).toList();
    }

    if (status != null) {
      list = list.where((p) => p.status == status).toList();
    }

    if (minAge != null) {
      list = list.where((p) => p.age >= minAge).toList();
    }

    if (maxAge != null) {
      list = list.where((p) => p.age <= maxAge).toList();
    }

    return list;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
