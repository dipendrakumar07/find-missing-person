import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/volunteer_rank.dart';
import 'auth_service.dart';
import 'found_report_service.dart';
import 'missing_person_repository.dart';
import 'saved_cases_service.dart';

/// Tracks real user app usage, reports, sightings, shares, and reunions
/// to compute dynamic volunteer ranks, XP, and unlockable badges.
class VolunteerRankService extends ChangeNotifier {
  static final VolunteerRankService _instance = VolunteerRankService._internal();
  factory VolunteerRankService() => _instance;

  VolunteerRankService._internal() {
    _attachRepoListeners();
    _loadForCurrentUser();
  }

  String _loadedUserId = '';
  final Set<String> _activeDates = {};
  int _sharesCount = 0;
  String? _lastSyncedSignature;
  bool _listenersAttached = false;

  void _attachRepoListeners() {
    if (_listenersAttached) return;
    _listenersAttached = true;

    AuthService().addListener(() {
      final uid = AuthService().userId;
      if (uid != _loadedUserId) {
        _loadForCurrentUser().then((_) => recordAppUse());
      }
    });

    MissingPersonRepository().addListener(_onUpstreamDataChanged);
    FoundReportService().addListener(_onUpstreamDataChanged);
    SavedCasesService().addListener(_onUpstreamDataChanged);
  }

  void _onUpstreamDataChanged() {
    notifyListeners();
    _syncRankToFirestore();
  }

  String _datesKey(String uid) => 'rank_active_dates_${uid.isEmpty ? 'guest' : uid}';
  String _sharesKey(String uid) => 'rank_shares_${uid.isEmpty ? 'guest' : uid}';

  Future<void> _loadForCurrentUser() async {
    final uid = AuthService().userId;
    _loadedUserId = uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      final dates = prefs.getStringList(_datesKey(uid)) ?? const [];
      _activeDates
        ..clear()
        ..addAll(dates);
      _sharesCount = prefs.getInt(_sharesKey(uid)) ?? 0;

      // Also pull cloud-saved activity if higher (e.g., fresh device sign-in)
      if (uid.isNotEmpty && !AuthService().isGuest) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .get()
              .timeout(const Duration(seconds: 4));
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            final cloudShares = (data['sharesCount'] as num?)?.toInt() ?? 0;
            final cloudDays = (data['activeDays'] as num?)?.toInt() ?? 0;
            if (cloudShares > _sharesCount) {
              _sharesCount = cloudShares;
              await prefs.setInt(_sharesKey(uid), _sharesCount);
            }
            if (cloudDays > _activeDates.length) {
              for (int i = _activeDates.length; i < cloudDays; i++) {
                _activeDates.add('cloud_day_$i');
              }
              await prefs.setStringList(_datesKey(uid), _activeDates.toList());
            }
          }
        } catch (_) {}
      }

      notifyListeners();
    } catch (_) {}
  }

  /// Records today's date as an active app usage day for the current user.
  Future<void> recordAppUse() async {
    final uid = AuthService().userId;
    if (uid != _loadedUserId) {
      await _loadForCurrentUser();
    }

    final now = DateTime.now();
    final todayKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final added = _activeDates.add(todayKey);
    if (added) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_datesKey(uid), _activeDates.toList());
      } catch (_) {}
      notifyListeners();
      _syncRankToFirestore();
    }
  }

  /// Records when the user shares an alert, case, or missing person poster.
  Future<void> recordShare() async {
    final uid = AuthService().userId;
    if (uid != _loadedUserId) {
      await _loadForCurrentUser();
    }

    _sharesCount += 1;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_sharesKey(uid), _sharesCount);
    } catch (_) {}

    notifyListeners();
    _syncRankToFirestore();
  }

  VolunteerRankProfile get currentUserProfile {
    final uid = AuthService().userId;
    return VolunteerRankCalculator.computeFromLists(
      userId: uid,
      allReports: MissingPersonRepository().reports,
      allFoundReports: FoundReportService().allFoundReports,
      activeDays: _activeDates.length,
      sharesCount: _sharesCount,
      savedCasesCount: SavedCasesService().ids.length,
    );
  }

  /// Computes live rank profile for any user (using their public reports, sightings,
  /// plus cloud-synced activeDays / sharesCount if provided).
  VolunteerRankProfile getProfileForUser(
    String userId, {
    int cloudActiveDays = 0,
    int cloudSharesCount = 0,
  }) {
    if (userId.isNotEmpty && userId == AuthService().userId) {
      return currentUserProfile;
    }
    return VolunteerRankCalculator.computeFromLists(
      userId: userId,
      allReports: MissingPersonRepository().reports,
      allFoundReports: FoundReportService().allFoundReports,
      activeDays: cloudActiveDays,
      sharesCount: cloudSharesCount,
      savedCasesCount: 0,
    );
  }

  Future<void> _syncRankToFirestore() async {
    final uid = AuthService().userId;
    if (uid.isEmpty || AuthService().isGuest) return;

    final profile = currentUserProfile;
    final signature =
        '$uid:${profile.xp}:${profile.tier}:${profile.reunitedCount}:${profile.activeDays}:${profile.sharesCount}';
    if (signature == _lastSyncedSignature) return;
    _lastSyncedSignature = signature;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'xp': profile.xp,
        'rankTier': profile.tier,
        'rankTitle': profile.rankTitle,
        'reunitedCount': profile.reunitedCount,
        'activeDays': profile.activeDays,
        'sharesCount': profile.sharesCount,
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
