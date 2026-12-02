import 'found_report.dart';
import 'missing_person.dart';

class VolunteerBadgeStatus {
  final String id;
  final String title;
  final String description;
  final String statusLabel;
  final bool isUnlocked;

  const VolunteerBadgeStatus({
    required this.id,
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.isUnlocked,
  });
}

class VolunteerRankTier {
  final int tier;
  final String title;
  final int minXp;
  final int colorValue;

  const VolunteerRankTier({
    required this.tier,
    required this.title,
    required this.minXp,
    required this.colorValue,
  });
}

class VolunteerRankProfile {
  final int xp;
  final int tier;
  final String rankTitle;
  final int tierColorValue;
  final int currentTierMinXp;
  final int? nextTierXp;
  final String? nextTierTitle;
  final int activeDays;
  final int reportsCount;
  final int verifiedReportsCount;
  final int sightingsCount;
  final int sharesCount;
  final int savedCasesCount;
  final int reunitedCount;
  final List<VolunteerBadgeStatus> badges;

  const VolunteerRankProfile({
    required this.xp,
    required this.tier,
    required this.rankTitle,
    required this.tierColorValue,
    required this.currentTierMinXp,
    required this.nextTierXp,
    required this.nextTierTitle,
    required this.activeDays,
    required this.reportsCount,
    required this.verifiedReportsCount,
    required this.sightingsCount,
    required this.sharesCount,
    required this.savedCasesCount,
    required this.reunitedCount,
    required this.badges,
  });

  String get tierBadgeText => 'TIER $tier • ${rankTitle.toUpperCase()}';

  int get xpRemainingForNext =>
      nextTierXp == null ? 0 : (nextTierXp! - xp).clamp(0, nextTierXp!);

  double get progressToNextTier {
    if (nextTierXp == null) return 1.0;
    final span = nextTierXp! - currentTierMinXp;
    if (span <= 0) return 1.0;
    return ((xp - currentTierMinXp) / span).clamp(0.0, 1.0);
  }
}

/// Pure deterministic calculator for real volunteer XP, ranks, and badges.
class VolunteerRankCalculator {
  static const int xpPerActiveDay = 5;
  static const int xpPerReport = 25;
  static const int xpPerVerifiedBonus = 15;
  static const int xpPerSighting = 40;
  static const int xpPerShare = 10;
  static const int xpPerSavedCase = 3;
  static const int xpPerReunion = 100;

  static const List<VolunteerRankTier> tiers = [
    VolunteerRankTier(tier: 1, title: 'Guardian', minXp: 0, colorValue: 0xFF2563EB),
    VolunteerRankTier(tier: 2, title: 'Active Searcher', minXp: 50, colorValue: 0xFF059669),
    VolunteerRankTier(tier: 3, title: 'Rescue Scout', minXp: 150, colorValue: 0xFF7C3AED),
    VolunteerRankTier(tier: 4, title: 'Community Hero', minXp: 350, colorValue: 0xFFD97706),
    VolunteerRankTier(tier: 5, title: 'Angel Legend', minXp: 700, colorValue: 0xFFDC2626),
  ];

  static VolunteerRankProfile computeFromLists({
    required String userId,
    required List<MissingPerson> allReports,
    required List<FoundReport> allFoundReports,
    int activeDays = 0,
    int sharesCount = 0,
    int savedCasesCount = 0,
  }) {
    final userReports =
        allReports.where((r) => userId.isNotEmpty && r.reportedBy == userId).toList();
    final reportsCount = userReports.length;
    final verifiedReportsCount = userReports.where((r) => r.isVerified).length;

    final userSightings =
        allFoundReports.where((f) => userId.isNotEmpty && f.reportedBy == userId).toList();
    final sightingsCount = userSightings.length;

    // Count real reunions:
    // 1) User's own missing person reports now marked 'Found'
    // 2) User's submitted sighting reports that matched a missing case & aren't dismissed
    final foundFromReports =
        userReports.where((r) => r.reportStatus.toLowerCase() == 'found').length;
    final matchedSightings = userSightings
        .where((f) => !f.isDismissed && f.missingPersonId.isNotEmpty)
        .length;
    final reunitedCount = foundFromReports + matchedSightings;

    return compute(
      activeDays: activeDays,
      reportsCount: reportsCount,
      verifiedReportsCount: verifiedReportsCount,
      sightingsCount: sightingsCount,
      sharesCount: sharesCount,
      savedCasesCount: savedCasesCount,
      reunitedCount: reunitedCount,
    );
  }

  static VolunteerRankProfile compute({
    int activeDays = 0,
    int reportsCount = 0,
    int verifiedReportsCount = 0,
    int sightingsCount = 0,
    int sharesCount = 0,
    int savedCasesCount = 0,
    int reunitedCount = 0,
  }) {
    final totalXp = (activeDays * xpPerActiveDay) +
        (reportsCount * xpPerReport) +
        (verifiedReportsCount * xpPerVerifiedBonus) +
        (sightingsCount * xpPerSighting) +
        (sharesCount * xpPerShare) +
        (savedCasesCount * xpPerSavedCase) +
        (reunitedCount * xpPerReunion);

    VolunteerRankTier currentTier = tiers.first;
    VolunteerRankTier? nextTier;
    for (int i = 0; i < tiers.length; i++) {
      if (totalXp >= tiers[i].minXp) {
        currentTier = tiers[i];
        nextTier = (i + 1 < tiers.length) ? tiers[i + 1] : null;
      }
    }

    final bool firstAlertUnlocked = activeDays >= 1 || reportsCount >= 1;
    final String firstAlertStatus = reportsCount > 0
        ? '$reportsCount Report${reportsCount == 1 ? '' : 's'}'
        : (activeDays > 0 ? '${activeDays}d Active' : 'Start Now');

    final bool eagleEyeUnlocked = sightingsCount >= 1 || savedCasesCount >= 3;
    final String eagleEyeStatus = sightingsCount >= 1
        ? '$sightingsCount Sighting${sightingsCount == 1 ? '' : 's'}'
        : (savedCasesCount >= 3
            ? '$savedCasesCount Watched'
            : '$savedCasesCount/3 Watched');

    final bool beaconUnlocked = sharesCount >= 2;
    final String beaconStatus =
        beaconUnlocked ? 'Shared x$sharesCount' : '$sharesCount/2 Shares';

    final bool angelFinderUnlocked = reunitedCount >= 1;
    final String angelFinderStatus =
        angelFinderUnlocked ? '$reunitedCount Found!' : '0/1 Found';

    final badges = <VolunteerBadgeStatus>[
      VolunteerBadgeStatus(
        id: 'first_alert',
        title: 'First Alert',
        description: 'Open the app actively or submit your first missing person report (+25 XP/report).',
        statusLabel: firstAlertStatus,
        isUnlocked: firstAlertUnlocked,
      ),
      VolunteerBadgeStatus(
        id: 'eagle_eye',
        title: 'Eagle Eye',
        description: 'Submit at least 1 sighting lead (+40 XP) or watch 3+ active cases (+3 XP each).',
        statusLabel: eagleEyeStatus,
        isUnlocked: eagleEyeUnlocked,
      ),
      VolunteerBadgeStatus(
        id: 'beacon',
        title: 'Beacon',
        description: 'Share 2 or more missing alerts / posters with the community (+10 XP/share).',
        statusLabel: beaconStatus,
        isUnlocked: beaconUnlocked,
      ),
      VolunteerBadgeStatus(
        id: 'angel_finder',
        title: 'Angel Finder',
        description: 'Help find or reunite at least 1 missing person with their family (+100 XP).',
        statusLabel: angelFinderStatus,
        isUnlocked: angelFinderUnlocked,
      ),
    ];

    return VolunteerRankProfile(
      xp: totalXp,
      tier: currentTier.tier,
      rankTitle: currentTier.title,
      tierColorValue: currentTier.colorValue,
      currentTierMinXp: currentTier.minXp,
      nextTierXp: nextTier?.minXp,
      nextTierTitle: nextTier?.title,
      activeDays: activeDays,
      reportsCount: reportsCount,
      verifiedReportsCount: verifiedReportsCount,
      sightingsCount: sightingsCount,
      sharesCount: sharesCount,
      savedCasesCount: savedCasesCount,
      reunitedCount: reunitedCount,
      badges: badges,
    );
  }
}
