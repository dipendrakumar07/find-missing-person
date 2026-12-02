import 'package:flutter_test/flutter_test.dart';
import 'package:find_missing_person/models/found_report.dart';
import 'package:find_missing_person/models/missing_person.dart';
import 'package:find_missing_person/models/volunteer_rank.dart';

MissingPerson _report({
  required String id,
  required String userId,
  String verification = 'Pending',
  String status = 'Missing',
}) {
  return MissingPerson(
    id: id,
    fullName: 'Person $id',
    age: 25,
    gender: 'Male',
    missingDate: DateTime(2026, 12, 1),
    lastSeenLocation: 'Delhi',
    description: 'desc',
    contactNumber: '+91 9999999999',
    reportDate: DateTime(2026, 12, 1),
    reportedBy: userId,
    verificationStatus: verification,
    reportStatus: status,
  );
}

FoundReport _sighting({
  required String id,
  required String userId,
  String missingPersonId = '',
}) {
  return FoundReport(
    id: id,
    missingPersonId: missingPersonId,
    missingPersonName: 'Match $id',
    foundLocation: 'Delhi',
    foundDate: DateTime(2026, 12, 2),
    description: 'spotted',
    contactNumber: '',
    reportedAt: DateTime(2026, 12, 2),
    reportedBy: userId,
  );
}

void main() {
  group('VolunteerRankCalculator', () {
    test('new user starts at Tier 1 Guardian with 0 XP and locked achievement badges', () {
      final profile = VolunteerRankCalculator.computeFromLists(
        userId: 'u1',
        allReports: const [],
        allFoundReports: const [],
      );

      expect(profile.xp, 0);
      expect(profile.tier, 1);
      expect(profile.rankTitle, 'Guardian');
      expect(profile.badges.every((b) => !b.isUnlocked), isTrue);
    });

    test('rank rises with app usage, reporting cases, sightings, shares, and finding persons', () {
      final reports = [
        _report(id: 'r1', userId: 'u1', verification: 'Verified', status: 'Missing'),
        _report(id: 'r2', userId: 'u1', verification: 'Verified', status: 'Found'),
        _report(id: 'r3', userId: 'other', verification: 'Verified', status: 'Found'),
      ];
      final sightings = [
        _sighting(id: 'f1', userId: 'u1', missingPersonId: 'r3'),
      ];

      final profile = VolunteerRankCalculator.computeFromLists(
        userId: 'u1',
        allReports: reports,
        allFoundReports: sightings,
        activeDays: 4, // 4 * 5 = 20
        sharesCount: 3, // 3 * 10 = 30
        savedCasesCount: 2, // 2 * 3 = 6
      );

      // Reports: 2*25=50, Verified: 2*15=30, Sightings: 1*40=40, Reunions: (1 Found report + 1 matched sighting)=2*100=200
      // Total = 20 + 30 + 6 + 50 + 30 + 40 + 200 = 376 XP -> Tier 4: Community Hero (350+)
      expect(profile.reportsCount, 2);
      expect(profile.verifiedReportsCount, 2);
      expect(profile.sightingsCount, 1);
      expect(profile.reunitedCount, 2);
      expect(profile.xp, 376);
      expect(profile.tier, 4);
      expect(profile.rankTitle, 'Community Hero');

      // All 4 badges unlocked!
      expect(profile.badges.every((b) => b.isUnlocked), isTrue);
    });

    test('tier 5 Angel Legend unlocks at 700+ XP', () {
      final profile = VolunteerRankCalculator.compute(
        activeDays: 10,
        reportsCount: 4,
        verifiedReportsCount: 4,
        sightingsCount: 2,
        sharesCount: 6,
        reunitedCount: 5,
      );

      expect(profile.xp, greaterThanOrEqualTo(700));
      expect(profile.tier, 5);
      expect(profile.rankTitle, 'Angel Legend');
      expect(profile.progressToNextTier, 1.0);
    });
  });
}
