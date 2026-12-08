import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/missing_person.dart';
import '../services/ai_vision_service.dart';
import '../services/auth_service.dart';
import '../services/community_alert_service.dart';
import '../services/found_report_service.dart';
import '../services/missing_person_repository.dart';
import '../widgets/amber_alert_banner.dart';
import '../widgets/app_photo_view.dart';
import '../widgets/create_post_card.dart';
import '../widgets/glass_card.dart';
import '../widgets/social_post_card.dart';
import '../widgets/volunteer_badge_card.dart';
import 'admin/admin_dashboard_screen.dart';
import '../services/app_settings_service.dart';
import '../services/saved_cases_service.dart';
import '../services/volunteer_rank_service.dart';
import '../utils/privacy_utils.dart';
import 'admin/confidential_tips_admin_screen.dart';
import 'confidential_tip_screen.dart';
import 'edit_profile_screen.dart';
import 'emergency_helplines_screen.dart';
import 'find_person_by_photo_screen.dart';
import 'login_screen.dart';
import 'matched_alerts_screen.dart';
import 'privacy_security_screen.dart';
import 'report_found_person_screen.dart';
import 'report_missing_screen.dart';
import 'safety_tips_screen.dart';
import 'saved_cases_screen.dart';
import 'search_filter_screen.dart';
import 'live_map_screen.dart';
import 'chat_inbox_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTabIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _profileCity = '';

  final List<String> _categories = [
    'All',
    'Near me',
    'Urgent Alert',
    'Children',
    'Adults',
    'Seniors',
    'Verified',
    'Found',
  ];

  String _lastSyncedUid = '';

  @override
  void initState() {
    super.initState();
    _lastSyncedUid = AuthService().userId;
    AuthService().addListener(_handleAuthChanged);
    _loadProfileCity();
    VolunteerRankService().recordAppUse();
    // Ensure fresh cloud fetch immediately on screen open
    MissingPersonRepository().refreshFromServer();
    FoundReportService().refreshFromServer();
  }

  void _handleAuthChanged() {
    final currentUid = AuthService().userId;
    if (AuthService().isLoggedIn && currentUid != _lastSyncedUid) {
      _lastSyncedUid = currentUid;
      _loadProfileCity();
      MissingPersonRepository().refreshFromServer();
      FoundReportService().refreshFromServer();
    }
  }

  Future<void> _loadProfileCity() async {
    try {
      final profile = await AuthService().getUserProfile();
      if (!mounted) return;
      setState(() {
        _profileCity = (profile['city'] ?? '').toString();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    AuthService().removeListener(_handleAuthChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _navigateToReportMissing() {
    if (AuthService().isLoggedIn) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ReportMissingScreen(),
        ),
      );
    } else {
      _showLoginPrompt();
    }
  }

  void _navigateToReportFound() {
    if (AuthService().isLoggedIn) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ReportFoundPersonScreen(),
        ),
      );
    } else {
      _showLoginPrompt();
    }
  }

  void _showLoginPrompt() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LoginScreen(
          onLoginSuccess: () {
            setState(() {});
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        final isLoggedIn = AuthService().isLoggedIn;

        // If not logged in, show clean unified Login / Sign Up screen directly
        if (!isLoggedIn) {
          return const LoginScreen();
        }

        // Authenticated Experience with 4 Modern Glass Tabs
        return Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: false,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: (_currentTabIndex == 1 || _currentTabIndex == 2) ? null : _buildAppBar(),
          body: GradientBackdrop(
            child: IndexedStack(
              index: _currentTabIndex,
              children: [
                _buildFeedTab(),
                const MatchedAlertsScreen(),
                const FindPersonByPhotoScreen(),
                _buildProfileTab(),
              ],
            ),
          ),
          bottomNavigationBar: _buildBottomNavigation(),
          floatingActionButton: _currentTabIndex == 0 ? _buildFloatingQuickActions() : null,
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.85), width: 1),
              ),
            ),
          ),
        ),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
              ),
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1D4ED8).withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.travel_explore_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FindMissingPerson',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  letterSpacing: -0.3,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                'Private community search',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: const Color(0xFF0F172A),
      actions: [
        // Emergency SOS Helplines Quick Action
        Container(
          margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EmergencyHelplinesScreen(),
                ),
              );
            },
            icon: const Icon(Icons.emergency_rounded, size: 14, color: Colors.white),
            label: const Text(
              'SOS 112',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
              elevation: 0,
              shape: const StadiumBorder(),
            ),
          ),
        ),
        if (AuthService().isCurrentAdmin)
          IconButton(
            icon: const Icon(Icons.shield_rounded, color: Color(0xFF2563EB)),
            tooltip: 'Admin Panel',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AdminDashboardScreen(),
                ),
              );
            },
          ),
        IconButton(
          icon: const Icon(Icons.map_rounded, color: Color(0xFF059669)),
          tooltip: 'Live Cases Map',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const LiveMapScreen(),
              ),
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.chat_bubble_rounded, color: Color(0xFF2563EB)),
          tooltip: 'Private Leads & Messages',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ChatInboxScreen(),
              ),
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.tune_rounded, color: Color(0xFF64748B)),
          tooltip: 'Advanced Filters',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const SearchFilterScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBottomNavigation() {
    return ListenableBuilder(
      listenable: MissingPersonRepository(),
      builder: (context, _) {
        final possibleMatchesCount = MissingPersonRepository()
            .reports
            .where((r) =>
                r.reportStatus.toLowerCase() == 'possible match' ||
                r.reportStatus.toLowerCase() == 'sighted')
            .length;

        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.92),
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildNavPillItem(
                        index: 0,
                        icon: Icons.dynamic_feed_rounded,
                        label: 'Feed',
                      ),
                      _buildNavPillItem(
                        index: 1,
                        icon: Icons.bolt_rounded,
                        label: 'Alerts',
                        badgeCount: possibleMatchesCount,
                        badgeColor: const Color(0xFFEA580C),
                      ),
                      _buildNavPillItem(
                        index: 2,
                        icon: Icons.camera_alt_rounded,
                        label: 'AI Match',
                      ),
                      _buildNavPillItem(
                        index: 3,
                        icon: Icons.person_rounded,
                        label: 'Account',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavPillItem({
    required int index,
    required IconData icon,
    required String label,
    int badgeCount = 0,
    Color badgeColor = const Color(0xFF1D4ED8),
  }) {
    final selected = _currentTabIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _currentTabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: selected
                ? const LinearGradient(
                    colors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
                  )
                : null,
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFF1D4ED8).withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: badgeCount > 0,
                label: Text('$badgeCount', style: const TextStyle(fontSize: 9.5)),
                backgroundColor: badgeColor,
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? Colors.white : const Color(0xFF64748B),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedTab() {
    return ListenableBuilder(
      listenable: MissingPersonRepository(),
      builder: (context, _) {
        final allReports = MissingPersonRepository().reports;
        final urgentReports = allReports
            .where((p) => p.isUrgent && p.reportStatus.toLowerCase() != 'found')
            .toList();
        final query = _searchController.text.trim().toLowerCase();

        var filtered = allReports;
        if (query.isNotEmpty) {
          filtered = filtered.where((p) {
            final matchesText = p.fullName.toLowerCase().contains(query) ||
                p.lastSeenLocation.toLowerCase().contains(query) ||
                p.description.toLowerCase().contains(query);
            if (PrivacyUtils.isAdmin) {
              return matchesText || p.contactNumber.contains(query);
            }
            return matchesText;
          }).toList();
        }

        if (_selectedCategory != 'All') {
          switch (_selectedCategory.toLowerCase()) {
            case 'urgent alert':
              filtered = filtered.where((p) => p.isUrgent).toList();
              break;
            case 'children':
              filtered = filtered.where((p) => p.age < 18).toList();
              break;
            case 'adults':
              filtered = filtered.where((p) => p.age >= 18 && p.age < 60).toList();
              break;
            case 'seniors':
              filtered = filtered.where((p) => p.age >= 60).toList();
              break;
            case 'verified':
              filtered = filtered.where((p) => p.isVerified).toList();
              break;
            case 'near me':
              final city = _profileCity.trim().toLowerCase();
              if (city.isNotEmpty) {
                filtered = filtered
                    .where((p) => p.lastSeenLocation.toLowerCase().contains(city))
                    .toList();
              }
              break;
            case 'found':
              filtered = filtered.where((p) => p.reportStatus.toLowerCase() == 'found').toList();
              break;
          }
        }

        if (AppSettingsService().preferNearby && _profileCity.trim().isNotEmpty) {
          final city = _profileCity.trim().toLowerCase();
          filtered = [...filtered]..sort((a, b) {
            final aNear = a.lastSeenLocation.toLowerCase().contains(city) ? 0 : 1;
            final bNear = b.lastSeenLocation.toLowerCase().contains(city) ? 0 : 1;
            return aNear.compareTo(bNear);
          });
        }

        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              MissingPersonRepository().refreshFromServer(),
              FoundReportService().refreshFromServer(),
            ]);
            if (mounted) setState(() {});
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 120.0),
            children: [
              // Active Community Reunited & Found Broadcast Alert
              ListenableBuilder(
                listenable: CommunityAlertService(),
                builder: (context, _) {
                  final alerts = CommunityAlertService().activeAlerts;
                  if (alerts.isEmpty) return const SizedBox.shrink();
                  final alert = alerts.first;
                  return GlassCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    borderRadius: 20,
                    borderColor: Colors.white.withValues(alpha: 0.35),
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF047857).withValues(alpha: 0.92),
                        const Color(0xFF10B981).withValues(alpha: 0.92),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Text(
                                    'REUNITED ALERT',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11.5,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  Spacer(),
                                  Text(
                                    'Verified Safe',
                                    style: TextStyle(color: Color(0xFFD1FAE5), fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${alert.personName} has been safely located!',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Active Amber Alert for urgent cases
              if (urgentReports.isNotEmpty) ...[
                AmberAlertBanner(person: urgentReports.first),
              ],

              _buildFeedHeroBanner(
                totalCases: allReports.length,
                foundCount: MissingPersonRepository().foundCount,
                isAdmin: AuthService().isCurrentAdmin,
              ),
              const SizedBox(height: 12),

              // 1. Sleek Glass Quick Report Card
              CreatePostCard(
                onReportMissingPressed: _navigateToReportMissing,
                onReportFoundPressed: _navigateToReportFound,
              ),
              _buildShortcutRow(),

              // 2. Frosted Search Input
              GlassCard(
                margin: const EdgeInsets.only(bottom: 12),
                borderRadius: 16,
                padding: EdgeInsets.zero,
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    filled: false,
                    hintText: 'Search by person name, city or location...',
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF1D4ED8), size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  ),
                ),
              ),

              // 3. Translucent Glass Category Pills
              SizedBox(
                height: 38,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSel = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedCategory = cat),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: isSel
                                ? const LinearGradient(
                                    colors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
                                  )
                                : null,
                            color: isSel ? null : Colors.white.withValues(alpha: 0.72),
                            border: Border.all(
                              color: isSel
                                  ? Colors.transparent
                                  : Colors.white.withValues(alpha: 0.92),
                            ),
                            boxShadow: isSel
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFF1D4ED8).withValues(alpha: 0.24),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              cat,
                              style: TextStyle(
                                color: isSel ? Colors.white : const Color(0xFF334155),
                                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // If Found category is selected, show celebration banner
              if (_selectedCategory == 'Found') ...[
                GlassCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  borderRadius: 18,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF059669).withValues(alpha: 0.92),
                      const Color(0xFF047857).withValues(alpha: 0.94),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.celebration_rounded, color: Colors.white, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reunited Loved Ones Gallery',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'These individuals were successfully located and safely reunited with their families.',
                              style: TextStyle(color: Color(0xFFD1FAE5), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 4. Feed Posts Stream List
              if (filtered.isEmpty)
                const GlassCard(
                  padding: EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                  borderRadius: 22,
                  child: Column(
                    children: [
                      Icon(Icons.inbox_rounded, size: 48, color: Color(0xFF94A3B8)),
                      SizedBox(height: 12),
                      Text(
                        'No posts found matching your criteria',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Try creating a new missing report post or clearing search filters.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((person) => SocialPostCard(person: person)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeedHeroBanner({
    required int totalCases,
    required int foundCount,
    required bool isAdmin,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 22,
      borderColor: Colors.white.withValues(alpha: 0.25),
      gradient: LinearGradient(
        colors: [
          const Color(0xFF0A0F1D).withValues(alpha: 0.94),
          const Color(0xFF1E3A8A).withValues(alpha: 0.94),
          const Color(0xFF0369A1).withValues(alpha: 0.92),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.shield_moon_rounded, color: Colors.white, size: 17),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Citizen Safety Network',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              GlassPill(
                backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.22),
                borderColor: const Color(0xFF34D399).withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(radius: 3.5, backgroundColor: Color(0xFF34D399)),
                    SizedBox(width: 5),
                    Text(
                      'PRIVATE',
                      style: TextStyle(
                        color: Color(0xFFA7F3D0),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            'AI face search, verified sightings & protected family alerts.',
            style: TextStyle(
              color: Color(0xFFE2E8F0),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          // Stats Row: Total cases is strictly for Admin only
          Row(
            children: [
              if (isAdmin) ...[
                _buildHeroStat('Registered Reports', '$totalCases', const Color(0xFF38BDF8), Icons.assignment_rounded),
                const SizedBox(width: 10),
                _buildHeroStat('Safely Reunited', '$foundCount', const Color(0xFF34D399), Icons.task_alt_rounded),
              ] else ...[
                _buildHeroStat('Safely Reunited', '$foundCount', const Color(0xFF34D399), Icons.task_alt_rounded),
                const SizedBox(width: 10),
                _buildHeroStat('Community Shield', 'Active', const Color(0xFF38BDF8), Icons.security_rounded),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // Hero Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => setState(() => _currentTabIndex = 2),
                  icon: const Icon(Icons.face_retouching_natural_rounded, size: 16),
                  label: const Text('Scan & Match Face'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1D4ED8),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _navigateToReportMissing,
                  icon: const Icon(Icons.campaign_rounded, size: 16),
                  label: const Text('Report Urgent'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStat(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withOpacity(0.75),
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToEditProfile() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditProfileScreen()),
    );
    if (updated == true && mounted) {
      setState(() {});
    }
  }

  Widget _buildProfileTab() {
    final displayName = AuthService().userDisplayName;
    final email = AuthService().userEmail;
    final isAdmin = AuthService().isCurrentAdmin;
    final isGuest = AuthService().isGuest;
    final currentUserId = AuthService().userId;

    return FutureBuilder<Map<String, dynamic>>(
      future: AuthService().getUserProfile(),
      builder: (context, snapshot) {
        final profile = snapshot.data ?? {};
        final profileName = (profile['displayName'] ?? '').toString().trim().isNotEmpty
            ? profile['displayName']
            : displayName;
        final profilePhoto = (profile['photoURL'] ?? '').toString().trim().isNotEmpty
            ? profile['photoURL']
            : AuthService().userPhotoUrl;
        final profilePhone = (profile['phoneNumber'] ?? '').toString();
        final profileCity = (profile['city'] ?? '').toString();
        final profileBio = (profile['bio'] ?? '').toString();
        final hideEmail = profile['hideEmail'] ?? true;
        final showPhone = profile['showPhone'] ?? true;
        final showCity = profile['showCity'] ?? true;

        return ListenableBuilder(
          listenable: Listenable.merge([
            MissingPersonRepository(),
            SavedCasesService(),
            AppSettingsService(),
          ]),
          builder: (context, _) {
            final allReports = MissingPersonRepository().reports;
            final totalReports = allReports.length;
            final verifiedReports = MissingPersonRepository().verifiedCount;

            // Filter ONLY the reports submitted by THIS user!
            final myReports = allReports.where((r) => r.reportedBy == currentUserId).toList();
            final myReportsCount = myReports.length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 120.0),
              children: [
                // 1. Distinct Frosted Violet & Indigo User Profile Card
                _buildUserProfileCard(
                  displayName: profileName,
                  email: email,
                  photoUrl: profilePhoto,
                  bio: profileBio,
                  phone: profilePhone,
                  city: profileCity,
                  userId: currentUserId,
                  isAdmin: isAdmin,
                  isGuest: isGuest,
                  hideEmail: hideEmail,
                  showPhone: showPhone,
                  showCity: showCity,
                ),
                const SizedBox(height: 14),

                // 2. Personal & Community Impact Stats (Glass Card)
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('My Reports', '$myReportsCount', const Color(0xFF7C3AED)),
                      if (isAdmin) ...[
                        _buildStatItem('Verified', '$verifiedReports', const Color(0xFF059669)),
                        _buildStatItem('Registered reports', '$totalReports', const Color(0xFF0F172A)),
                      ] else ...[
                        _buildStatItem('Saved', '${SavedCasesService().ids.length}', const Color(0xFF1D4ED8)),
                        _buildStatItem('Privacy', 'On', const Color(0xFF059669)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. User's Own Submitted Reports Section ("My Timeline Posts")
                _buildMyTimelineSection(myReports, myReportsCount, profilePhoto),
                const SizedBox(height: 16),

                // 4. Citizen Safety Volunteer Badges
                const VolunteerBadgeCard(),
                const SizedBox(height: 14),

                // 5. Admin Shortcut (if Admin)
                if (isAdmin) ...[
                  ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    leading: const Icon(Icons.admin_panel_settings_rounded, color: Color(0xFF7C3AED)),
                    title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Total registered reports, verification and confidential tips'),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const AdminDashboardScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    leading: const Icon(Icons.mark_email_unread_rounded, color: Color(0xFF0F172A)),
                    title: const Text('Confidential tips inbox', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Private sightings hidden from the public feed'),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const ConfidentialTipsAdminScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.lock_outline_rounded, color: Color(0xFF7C3AED)),
                  title: const Text('Confidential tip', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Send a private sighting to admins only', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const ConfidentialTipScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.bookmark_rounded, color: Color(0xFF1D4ED8)),
                  title: const Text('Saved Cases', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Private watchlist stored only on this device', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const SavedCasesScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.map_rounded, color: Color(0xFF059669)),
                  title: const Text('Live Cases Map', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Interactive GPS map with city clusters and radius search', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const LiveMapScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.chat_bubble_rounded, color: Color(0xFF2563EB)),
                  title: const Text('Private Messages & Leads', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Protected 1-on-1 chats between volunteers and reporters', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const ChatInboxScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.privacy_tip_rounded, color: Color(0xFF0F172A)),
                  title: const Text('Privacy & Security', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Hidden contacts, private tips & biometric encryption', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const PrivacySecurityScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.health_and_safety_rounded, color: Color(0xFFEA580C)),
                  title: const Text('Safety Tips', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('How to help without putting families at risk', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const SafetyTipsScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),

                // 6. Emergency Helplines
                ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  leading: const Icon(Icons.phone_in_talk_rounded, color: Color(0xFFDC2626)),
                  title: const Text('Emergency Helplines (SOS 112)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('National 112, Police 100, Childline 1098 & Checklist', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const EmergencyHelplinesScreen()),
                    );
                  },
                ),
                const SizedBox(height: 10),
                if (isAdmin) ...[
                  ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    leading: const Icon(Icons.psychology_rounded, color: Color(0xFF7C3AED)),
                    title: const Text('Biometric Diagnostics (Admin)', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('On-device facial biometric engine diagnostics', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                    onTap: () => AiVisionService.showAiConfigDialog(context),
                  ),
                  const SizedBox(height: 20),
                ] else
                  const SizedBox(height: 20),

                // 8. Sign Out Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await AuthService().signOut();
                    },
                    icon: const Icon(Icons.logout_rounded, color: Color(0xFFDC2626)),
                    label: const Text(
                      'Log Out',
                      style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFDC2626)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildUserProfileCard({
    required String displayName,
    required String email,
    String? photoUrl,
    required String bio,
    required String phone,
    required String city,
    required String userId,
    required bool isAdmin,
    required bool isGuest,
    required bool hideEmail,
    required bool showPhone,
    required bool showCity,
  }) {
    final friendlyId = userId.length >= 6 ? userId.substring(0, 6).toUpperCase() : 'CITIZEN';

    return GlassCard(
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Royal Violet & Indigo Gradient Cover Banner
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 118,
                width: double.infinity,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(21)),
                  gradient: LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFF0284C7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.shield_rounded, color: Colors.white, size: 13),
                          const SizedBox(width: 4),
                          Text(
                            'ID: #$friendlyId',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Overlapping Profile Avatar
              Positioned(
                left: 16,
                bottom: -38,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 86,
                      height: 86,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: (photoUrl != null && photoUrl.trim().isNotEmpty)
                            ? AppPhotoView(
                                photoUrl: photoUrl,
                                width: 86,
                                height: 86,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                color: const Color(0xFFF3E8FF),
                                child: const Icon(
                                  Icons.person_rounded,
                                  size: 52,
                                  color: Color(0xFF7C3AED),
                                ),
                              ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _navigateToEditProfile,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.camera_alt_rounded, size: 13, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 44),

          // 3. User Name, ID & Badges
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.verified_rounded, color: Color(0xFF7C3AED), size: 19),
                    if (isAdmin) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'ADMIN',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),

                // User Unique Volunteer ID Badge
                Container(
                  margin: const EdgeInsets.only(top: 2, bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Volunteer ID: #FMP-$friendlyId',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6D28D9),
                    ),
                  ),
                ),

                // Bio
                Text(
                  bio.isNotEmpty ? bio : 'Community Safety Volunteer · Helping locate lost loved ones',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Action Buttons (Edit Profile + Post Report)
                Row(
                  children: [
                    // Edit Profile Button (Soft Violet Pill)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _navigateToEditProfile,
                        icon: const Icon(Icons.edit_rounded, size: 15),
                        label: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF5F3FF),
                          foregroundColor: const Color(0xFF6D28D9),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Add Report Button (Solid Royal Violet Pill)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _navigateToReportMissing,
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Post Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 12),

                // 5. Details section with Privacy
                const Text(
                  'Details & Privacy',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),

                // Email Row (Shows Protected if hideEmail is true)
                if (hideEmail) ...[
                  _buildDetailRow(
                    Icons.lock_outline_rounded,
                    'Email: Private · Hidden from other users',
                    isProtected: true,
                  ),
                  const SizedBox(height: 8),
                ] else ...[
                  _buildDetailRow(Icons.mail_rounded, email),
                  const SizedBox(height: 8),
                ],

                // Phone Row (Only if user has permitted showPhone)
                if (phone.isNotEmpty && showPhone) ...[
                  _buildDetailRow(Icons.phone_rounded, 'Phone: $phone'),
                  const SizedBox(height: 8),
                ],

                // City Row (Only if user has permitted showCity)
                if (city.isNotEmpty && showCity) ...[
                  _buildDetailRow(Icons.location_on_rounded, 'Lives in $city'),
                  const SizedBox(height: 8),
                ],

                _buildDetailRow(Icons.volunteer_activism_rounded, 'Role: Citizen Responder & Search Volunteer'),
                const SizedBox(height: 8),
                _buildDetailRow(Icons.access_time_filled_rounded, 'Joined FindMissingPerson Network'),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String text, {bool isProtected = false}) {
    return Row(
      children: [
        Icon(icon, size: 17, color: isProtected ? const Color(0xFF7C3AED) : const Color(0xFF64748B)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: isProtected ? const Color(0xFF6D28D9) : const Color(0xFF1E293B),
              fontWeight: isProtected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMyTimelineSection(List<MissingPerson> myReports, int myReportsCount, String? profilePhoto) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Facebook-Style Timeline Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.dynamic_feed_rounded, color: Color(0xFF7C3AED), size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  'My Timeline Posts ($myReportsCount)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: _navigateToReportMissing,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('+ New Report', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Facebook-Style "Create Post / Report" Box on Profile
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: (profilePhoto != null && profilePhoto.isNotEmpty)
                      ? AppPhotoView(
                          photoUrl: profilePhoto,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: const Color(0xFFF3E8FF),
                          child: const Icon(Icons.person_rounded, color: Color(0xFF7C3AED), size: 22),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: _navigateToReportMissing,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Text(
                      'Report a missing or sighted person...',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.add_photo_alternate_rounded, color: Color(0xFF059669), size: 22),
                tooltip: 'Report with photo',
                onPressed: _navigateToReportMissing,
              ),
            ],
          ),
        ),

        // 3. User Posts Stream (strictly this user's posts rendered as SocialPostCard)
        if (myReports.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF3E8FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.post_add_rounded, size: 36, color: Color(0xFF7C3AED)),
                ),
                const SizedBox(height: 12),
                const Text(
                  'No Posts on Your Timeline Yet',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Only missing and sighted reports you create will appear on your profile wall. The community feed shows reports from all users.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _navigateToReportMissing,
                  icon: const Icon(Icons.campaign_rounded, size: 16),
                  label: const Text('Post Your First Report'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          )
        else
          ...myReports.map(
            (report) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SocialPostCard(
                person: report,
                onStatusChanged: () => setState(() {}),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildShortcutRow() {
    final actions = [
      _QuickStoryItem(
        title: 'Report\nMissing',
        icon: Icons.campaign_rounded,
        gradient: const [Color(0xFFEF4444), Color(0xFFDC2626)],
        onTap: _navigateToReportMissing,
      ),
      _QuickStoryItem(
        title: 'Saw\nSomeone?',
        icon: Icons.visibility_rounded,
        gradient: const [Color(0xFF10B981), Color(0xFF059669)],
        onTap: _navigateToReportFound,
      ),
      _QuickStoryItem(
        title: 'Live\nMap',
        icon: Icons.map_rounded,
        gradient: const [Color(0xFF0D9488), Color(0xFF0F766E)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LiveMapScreen()),
          );
        },
      ),
      _QuickStoryItem(
        title: 'AI Face\nMatch',
        icon: Icons.auto_awesome,
        gradient: const [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
        onTap: () => setState(() => _currentTabIndex = 2),
      ),
      _QuickStoryItem(
        title: 'Private\nTip',
        icon: Icons.lock_rounded,
        gradient: const [Color(0xFF6366F1), Color(0xFF4F46E5)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ConfidentialTipScreen()),
          );
        },
      ),
      _QuickStoryItem(
        title: 'Private\nChats',
        icon: Icons.mark_chat_unread_rounded,
        gradient: const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ChatInboxScreen()),
          );
        },
      ),
      _QuickStoryItem(
        title: 'SOS\n112',
        icon: Icons.emergency_rounded,
        gradient: const [Color(0xFFF43F5E), Color(0xFFE11D48)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const EmergencyHelplinesScreen()),
          );
        },
      ),
      _QuickStoryItem(
        title: 'Near\nMe',
        icon: Icons.near_me_rounded,
        gradient: const [Color(0xFF06B6D4), Color(0xFF0891B2)],
        onTap: () => setState(() => _selectedCategory = 'Near me'),
      ),
      _QuickStoryItem(
        title: 'Saved\nCases',
        icon: Icons.bookmark_rounded,
        gradient: const [Color(0xFF3B82F6), Color(0xFF2563EB)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SavedCasesScreen()),
          );
        },
      ),
      _QuickStoryItem(
        title: 'Safety\nTips',
        icon: Icons.health_and_safety_rounded,
        gradient: const [Color(0xFFF97316), Color(0xFFEA580C)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SafetyTipsScreen()),
          );
        },
      ),
    ];

    return Container(
      height: 98,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: actions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = actions[index];
          return InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 66,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: item.gradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: item.gradient.first.withOpacity(0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(item.icon, color: Colors.white, size: 23),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                      height: 1.15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFloatingQuickActions() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            colors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D4ED8).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: _showQuickActionSheet,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          highlightElevation: 0,
          shape: const StadiumBorder(),
          icon: const Icon(Icons.add_rounded, size: 22),
          label: const Text(
            'Quick Action',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
      ),
    );
  }

  void _showQuickActionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Quick Citizen Actions',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildQuickActionTile(
                icon: Icons.campaign_rounded,
                color: const Color(0xFFDC2626),
                title: 'Report Missing Person',
                subtitle: 'Submit new missing case with photos & details',
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateToReportMissing();
                },
              ),
              const SizedBox(height: 10),
              _buildQuickActionTile(
                icon: Icons.visibility_rounded,
                color: const Color(0xFF059669),
                title: 'Report Found / Sighted Person',
                subtitle: 'Notify community and authorities about someone found',
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateToReportFound();
                },
              ),
              const SizedBox(height: 10),
              _buildQuickActionTile(
                icon: Icons.camera_alt_rounded,
                color: const Color(0xFF7C3AED),
                title: 'AI Photo Face Match',
                subtitle: 'Scan a face to automatically find database matches',
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _currentTabIndex = 2);
                },
              ),
              const SizedBox(height: 10),
              _buildQuickActionTile(
                icon: Icons.lock_rounded,
                color: const Color(0xFF7C3AED),
                title: 'Confidential Tip',
                subtitle: 'Send a private sighting only administrators can read',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ConfidentialTipScreen()),
                  );
                },
              ),
              const SizedBox(height: 10),
              _buildQuickActionTile(
                icon: Icons.health_and_safety_rounded,
                color: const Color(0xFFEA580C),
                title: 'Safety & Golden Hour Guide',
                subtitle: 'Steps to take during the critical first 48 hours',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SafetyTipsScreen()),
                  );
                },
              ),
              const SizedBox(height: 10),
              _buildQuickActionTile(
                icon: Icons.emergency_rounded,
                color: const Color(0xFFEA580C),
                title: 'Emergency SOS & Helplines (112)',
                subtitle: 'National emergency directory and Golden Hour checklist',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EmergencyHelplinesScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF94A3B8)),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _QuickStoryItem {
  final String title;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _QuickStoryItem({
    required this.title,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });
}
