import 'package:flutter/material.dart';
import '../models/volunteer_rank.dart';
import '../services/volunteer_rank_service.dart';

class VolunteerBadgeCard extends StatelessWidget {
  final VolunteerRankProfile? overrideProfile;

  const VolunteerBadgeCard({super.key, this.overrideProfile});

  static IconData _iconForBadge(String id) {
    switch (id) {
      case 'first_alert':
        return Icons.shield_rounded;
      case 'eagle_eye':
        return Icons.auto_awesome_rounded;
      case 'beacon':
        return Icons.share_rounded;
      case 'angel_finder':
        return Icons.favorite_rounded;
      default:
        return Icons.verified_rounded;
    }
  }

  static Color _colorForBadge(String id) {
    switch (id) {
      case 'first_alert':
        return const Color(0xFF2563EB);
      case 'eagle_eye':
        return const Color(0xFF7C3AED);
      case 'beacon':
        return const Color(0xFF059669);
      case 'angel_finder':
        return const Color(0xFFEA580C);
      default:
        return const Color(0xFF2563EB);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (overrideProfile != null) {
      return _buildCard(context, overrideProfile!);
    }

    return ListenableBuilder(
      listenable: VolunteerRankService(),
      builder: (context, _) {
        final profile = VolunteerRankService().currentUserProfile;
        return _buildCard(context, profile);
      },
    );
  }

  Widget _buildCard(BuildContext context, VolunteerRankProfile profile) {
    final tierColor = Color(profile.tierColorValue);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header with Dynamic Rank Tier Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium_rounded, color: tierColor, size: 24),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'Citizen Safety Rank',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _showRankGuideSheet(context, profile),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [tierColor, tierColor.withOpacity(0.82)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile.tierBadgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.info_outline_rounded, color: Colors.white, size: 12),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 2. Live XP & Progress Bar to Next Tier
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${profile.xp} XP Earned',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: tierColor,
                      ),
                    ),
                    Text(
                      profile.nextTierTitle != null
                          ? '${profile.xpRemainingForNext} XP to Tier ${profile.tier + 1}: ${profile.nextTierTitle}'
                          : '🏆 Highest Rank Achieved!',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: profile.progressToNextTier,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(tierColor),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildMiniStat('${profile.activeDays}d Used', const Color(0xFF2563EB)),
                    _buildMiniStat('${profile.reportsCount} Reports', const Color(0xFF7C3AED)),
                    _buildMiniStat('${profile.sightingsCount} Leads', const Color(0xFF059669)),
                    _buildMiniStat('${profile.reunitedCount} Found', const Color(0xFFEA580C)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Dynamic Unlockable Badges Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: profile.badges.map((badge) {
              return Expanded(
                child: InkWell(
                  onTap: () => _showRankGuideSheet(context, profile, focusBadge: badge),
                  borderRadius: BorderRadius.circular(12),
                  child: _buildBadgeItem(
                    icon: _iconForBadge(badge.id),
                    color: _colorForBadge(badge.id),
                    label: badge.title,
                    status: badge.statusLabel,
                    isUnlocked: badge.isUnlocked,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildBadgeItem({
    required IconData icon,
    required Color color,
    required String label,
    required String status,
    required bool isUnlocked,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: !isUnlocked ? const Color(0xFFF1F5F9) : color.withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: !isUnlocked ? const Color(0xFFCBD5E1) : color.withOpacity(0.35),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  icon,
                  color: !isUnlocked ? const Color(0xFF94A3B8) : color,
                  size: 22,
                ),
              ),
              if (isUnlocked)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(Icons.check_rounded, size: 10, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: !isUnlocked ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
            ),
          ),
          Text(
            status,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              color: !isUnlocked ? const Color(0xFF94A3B8) : color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showRankGuideSheet(
    BuildContext context,
    VolunteerRankProfile profile, {
    VolunteerBadgeStatus? focusBadge,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  focusBadge != null
                      ? '${focusBadge.title} Badge & Rank System'
                      : 'How Ranks & Badges Work',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your rank grows automatically as you use the app, report cases, submit sightings, and help reunite families. Current XP: ${profile.xp}',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.35),
                ),
                if (focusBadge != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: focusBadge.isUnlocked
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: focusBadge.isUnlocked
                            ? const Color(0xFFA7F3D0)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${focusBadge.title} • ${focusBadge.isUnlocked ? "Unlocked (${focusBadge.statusLabel})" : "Locked (${focusBadge.statusLabel})"}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          focusBadge.description,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  'Earn XP Automatically',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 6),
                _xpRuleRow('🎉 Person Found / Reunited', '+100 XP each'),
                _xpRuleRow('👁️ Submit Sighting / Lead', '+40 XP each'),
                _xpRuleRow('📋 Report Missing Person', '+25 XP each (+15 Verified)'),
                _xpRuleRow('📢 Share Poster / Alert', '+10 XP each'),
                _xpRuleRow('📅 Daily App Usage', '+5 XP per active day'),
                _xpRuleRow('🔖 Save / Monitor Case', '+3 XP each'),
                const SizedBox(height: 14),
                const Text(
                  'Guardian Tiers',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 6),
                ...VolunteerRankCalculator.tiers.map((t) {
                  final isCurrent = t.tier == profile.tier;
                  final tierColor = Color(t.colorValue);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isCurrent ? tierColor.withOpacity(0.1) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isCurrent ? tierColor : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Tier ${t.tier}: ${t.title}${isCurrent ? " (You)" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                            color: isCurrent ? tierColor : const Color(0xFF334155),
                          ),
                        ),
                        Text(
                          '${t.minXp}+ XP',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: isCurrent ? tierColor : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _xpRuleRow(String label, String xpText) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
          Text(
            xpText,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2563EB),
            ),
          ),
        ],
      ),
    );
  }
}
