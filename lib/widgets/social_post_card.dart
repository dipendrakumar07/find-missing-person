import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/missing_person.dart';
import '../screens/admin/admin_edit_report_screen.dart';
import '../screens/match_result_screen.dart';
import '../screens/person_detail_screen.dart';
import '../screens/public_profile_screen.dart';
import '../screens/report_sighting_dialog.dart';
import '../services/auth_service.dart';
import '../services/missing_person_repository.dart';
import '../services/photo_matching_service.dart';
import '../services/confidential_tip_service.dart';
import '../services/saved_cases_service.dart';
import '../services/volunteer_rank_service.dart';
import '../utils/privacy_utils.dart';
import 'app_photo_view.dart';
import 'full_screen_image_viewer.dart';
import 'missing_poster_dialog.dart';
import 'verified_badge.dart';
import '../screens/chat_inbox_screen.dart';
import '../screens/chat_screen.dart';
import '../screens/live_map_screen.dart';

class SocialPostCard extends StatefulWidget {
  final MissingPerson person;
  final VoidCallback? onStatusChanged;

  const SocialPostCard({
    super.key,
    required this.person,
    this.onStatusChanged,
  });

  @override
  State<SocialPostCard> createState() => _SocialPostCardState();
}

class _SocialPostCardState extends State<SocialPostCard> {
  bool _isCheckingAi = false;

  String _formatDate(DateTime dt) {
    return DateFormat('dd MMM yyyy').format(dt);
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('dd MMM').format(dt);
  }

  Future<void> _contactReporter(String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) _showCopyPhoneDialog(phoneNumber);
      }
    } catch (_) {
      if (mounted) _showCopyPhoneDialog(phoneNumber);
    }
  }

  void _showCopyPhoneDialog(String phoneNumber) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.phone_rounded, color: Color(0xFF2563EB)),
            SizedBox(width: 8),
            Text('Contact Reporter', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Reporter Phone Number:', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            const SizedBox(height: 6),
            SelectableText(
              PrivacyUtils.displayPhone(
                phoneNumber,
                canView: PrivacyUtils.canViewContact(widget.person),
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              if (!PrivacyUtils.canViewContact(widget.person)) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Full number is private. Use Call to contact the reporter.'),
                    backgroundColor: Color(0xFF1D4ED8),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }
              Clipboard.setData(ClipboardData(text: phoneNumber));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Contact number copied to clipboard.'),
                  backgroundColor: Color(0xFF16A34A),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Number'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _sharePost() {
    final p = widget.person;
    final text = '🚨 MISSING PERSON ALERT 🚨\n\n'
        'Name: ${p.fullName}\n'
        'Age / Gender: ${p.age} yrs, ${p.gender}\n'
        'Last Seen Location: ${p.lastSeenLocation}\n'
        'Missing Date: ${_formatDate(p.missingDate)}\n'
        'Description: ${p.description}\n\n'
        '${PrivacyUtils.shareContactLine(p)}\n'
        'Shared via FindMissingPerson Community Portal';

    Clipboard.setData(ClipboardData(text: text));
    VolunteerRankService().recordShare();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Missing person post alert copied to clipboard! You can paste and share anywhere.'),
        backgroundColor: Color(0xFF2563EB),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _checkAiMatchForThisPost() async {
    final p = widget.person;
    if (p.photoUrl == null || p.photoUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This post does not have a photo for AI matching.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isCheckingAi = true;
    });

    try {
      final allReports = MissingPersonRepository()
          .reports
          .where((r) => r.id != p.id)
          .toList();

      final matches = await PhotoMatchingService().findMatches(
        photoUrl: p.photoUrl,
        existingReports: allReports,
      );

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MatchResultScreen(
            matches: matches,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('AI matching notice: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingAi = false;
        });
      }
    }
  }

  Future<void> _flagPost() async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Report a concern', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This note is sent privately to administrators. It is not posted on the public feed.',
              style: TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Why should this report be reviewed?',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send')),
        ],
      ),
    );
    if (confirmed == true && reasonController.text.trim().isNotEmpty) {
      await ConfidentialTipService().submit(
        location: 'Flagged case: ${widget.person.fullName}',
        details: reasonController.text.trim(),
        photoNote: widget.person.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Concern sent privately to administrators.'),
          backgroundColor: Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    reasonController.dispose();
  }

  void _confirmDeletePost() {
    final currentUserId = AuthService().userId;
    final isOwner = (widget.person.reportedBy != null && widget.person.reportedBy == currentUserId) || AuthService().isCurrentAdmin;
    if (!isOwner) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only the author who created this post or an admin can delete it.'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Delete Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          'Are you sure you want to delete the report for "${widget.person.fullName}"? This action cannot be undone.',
          style: const TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await MissingPersonRepository().deleteReport(widget.person.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Report for "${widget.person.fullName}" has been deleted.'),
                    backgroundColor: const Color(0xFFDC2626),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final isFound = person.reportStatus.toLowerCase() == 'found';
    final isPossibleMatch =
        person.reportStatus.toLowerCase() == 'possible match' ||
            person.reportStatus.toLowerCase() == 'sighted';
    final currentUserId = AuthService().userId;
    final isOwner = (person.reportedBy != null && person.reportedBy == currentUserId) || AuthService().isCurrentAdmin;
    final isMe = person.reportedBy != null && person.reportedBy == currentUserId;

    // Reporter Display Identity (Facebook Style: Post header shows who reported this case)
    final reporterDisplayName = isMe
        ? '${AuthService().userDisplayName} (You)'
        : (person.reporterName != null && person.reporterName!.trim().isNotEmpty)
            ? person.reporterName!.trim()
            : (person.reportedBy != null && person.reportedBy!.length >= 6)
                ? 'Volunteer #FMP-${person.reportedBy!.substring(0, 6).toUpperCase()}'
                : 'Citizen Volunteer';
    final reporterPhoto = isMe ? AuthService().userPhotoUrl : person.reporterPhoto;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFound
              ? const Color(0xFF10B981)
              : isPossibleMatch
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFE2E8F0),
          width: (isFound || isPossibleMatch) ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Post Header (Facebook Style with Reporter Avatar, Name, Relative Time, and Options)
          Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Reporter Profile Avatar
                GestureDetector(
                  onTap: () {
                    if (person.reportedBy != null && person.reportedBy!.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PublicProfileScreen(
                            userId: person.reportedBy!,
                            fallbackName: reporterDisplayName,
                          ),
                        ),
                      );
                    }
                  },
                  child: ClipOval(
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E8FF),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: (reporterPhoto != null && reporterPhoto.isNotEmpty)
                          ? AppPhotoView(
                              photoUrl: reporterPhoto,
                              width: 42,
                              height: 42,
                              fit: BoxFit.cover,
                              placeholderIcon: Icons.person_rounded,
                            )
                          : Center(
                              child: Text(
                                reporterDisplayName.isNotEmpty ? reporterDisplayName[0].toUpperCase() : 'V',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Color(0xFF7C3AED),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Reporter Name & Post Timestamp
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: GestureDetector(
                              onTap: () {
                                if (person.reportedBy != null && person.reportedBy!.isNotEmpty) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PublicProfileScreen(
                                        userId: person.reportedBy!,
                                        fallbackName: reporterDisplayName,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Text(
                                reporterDisplayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                  color: Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'REPORTER',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2563EB),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.public_rounded, size: 12, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text(
                            'Reported a case · ${_timeAgo(person.reportDate)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                ListenableBuilder(
                  listenable: SavedCasesService(),
                  builder: (context, _) {
                    final saved = SavedCasesService().isSaved(person.id);
                    return IconButton(
                      tooltip: saved ? 'Remove from saved' : 'Save privately',
                      icon: Icon(
                        saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        color: saved ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
                      ),
                      onPressed: () async {
                        await SavedCasesService().toggle(person.id);
                      },
                    );
                  },
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20, color: Color(0xFF64748B)),
                  padding: EdgeInsets.zero,
                  onSelected: (value) {
                    if (value == 'details') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PersonDetailScreen(personId: person.id),
                        ),
                      );
                    } else if (value == 'share') {
                      _sharePost();
                    } else if (value == 'poster') {
                      MissingPosterDialog.show(context, person);
                    } else if (value == 'profile' && person.reportedBy != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PublicProfileScreen(userId: person.reportedBy!),
                        ),
                      );
                    } else if (value == 'edit') {
                      if (isOwner) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AdminEditReportScreen(report: person),
                          ),
                        );
                      }
                    } else if (value == 'delete') {
                      if (isOwner) {
                        _confirmDeletePost();
                      }
                    } else if (value == 'flag') {
                      _flagPost();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Row(
                        children: [
                          Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF2563EB)),
                          SizedBox(width: 8),
                          Text('View Details'),
                        ],
                      ),
                    ),
                    if (person.reportedBy != null && person.reportedBy!.isNotEmpty)
                      const PopupMenuItem(
                        value: 'profile',
                        child: Row(
                          children: [
                            Icon(Icons.account_circle_outlined, size: 18, color: Color(0xFF7C3AED)),
                            SizedBox(width: 8),
                            Text('View Reporter Profile'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'share',
                      child: Row(
                        children: [
                          Icon(Icons.share_outlined, size: 18, color: Color(0xFF0F172A)),
                          SizedBox(width: 8),
                          Text('Share Alert'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'poster',
                      child: Row(
                        children: [
                          Icon(Icons.picture_as_pdf_outlined, size: 18, color: Color(0xFFDC2626)),
                          SizedBox(width: 8),
                          Text('Generate Notice Poster'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'flag',
                      child: Row(
                        children: [
                          Icon(Icons.flag_outlined, size: 18, color: Color(0xFFB45309)),
                          SizedBox(width: 8),
                          Text('Report concern'),
                        ],
                      ),
                    ),
                    if (isOwner) ...[
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFF2563EB)),
                            SizedBox(width: 8),
                            Text('Edit Post'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                            SizedBox(width: 8),
                            Text('Delete Post', style: TextStyle(color: Color(0xFFDC2626))),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // 2. Facebook-Style Missing Person Subject Headline Card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isFound
                    ? const Color(0xFFF0FDF4)
                    : isPossibleMatch
                        ? const Color(0xFFFFFBEB)
                        : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isFound
                      ? const Color(0xFFBBF7D0)
                      : isPossibleMatch
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isFound
                              ? const Color(0xFF16A34A)
                              : isPossibleMatch
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isFound
                              ? '🎉 REUNITED / FOUND'
                              : isPossibleMatch
                                  ? '⚡ SIGHTED / POSSIBLE MATCH'
                                  : '🚨 MISSING PERSON REPORT',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Age: ${person.age} · ${person.gender}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          person.fullName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      if (person.isVerified) ...[
                        const SizedBox(width: 6),
                        const VerifiedBadge(isSmall: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFFEF4444)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Last seen: ${person.lastSeenLocation} · ${DateFormat('dd MMM yyyy').format(person.missingDate)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 3. Post Details & Key Information Grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LiveMapScreen(focusPerson: person),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_rounded, size: 16, color: Color(0xFFEF4444)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Last seen: ${person.lastSeenLocation}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.map_outlined, size: 14, color: Color(0xFF059669)),
                        const SizedBox(width: 4),
                        Text(
                          '${person.age}y • ${person.gender}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (person.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    person.description,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF1E293B),
                      height: 1.4,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (person.sightings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.remove_red_eye_rounded, size: 14, color: Color(0xFF1D4ED8)),
                        const SizedBox(width: 5),
                        Text(
                          '${person.sightings.length} community ${person.sightings.length == 1 ? "sighting" : "sightings"} reported',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3. Post Photo Banner (Facebook Style Uncropped & Full Screen on Tap)
          if (person.photoUrl != null && person.photoUrl!.isNotEmpty)
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => FullScreenImageViewer(
                      photoUrl: person.photoUrl!,
                      title: person.fullName,
                      subtitle: 'Age ${person.age} · Missing from ${person.lastSeenLocation}',
                    ),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 380, minHeight: 220),
                color: const Color(0xFF0F172A),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AppPhotoView(
                      photoUrl: person.photoUrl,
                      width: double.infinity,
                      height: 320,
                      fit: BoxFit.contain, // Uncropped photo
                      placeholderIcon: Icons.person_rounded,
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fullscreen_rounded, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Tap to view full',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),
          const Divider(height: 1),

          // 4. Facebook-Style Interactive Action Buttons
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                // 1. Contact Reporter Button
                TextButton.icon(
                  onPressed: () => _contactReporter(person.contactNumber),
                  icon: const Icon(Icons.call_rounded, size: 16, color: Color(0xFF2563EB)),
                  label: const Text(
                    'Contact',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),

                // 2. Private In-App Chat Button
                TextButton.icon(
                  onPressed: () {
                    if (isMe) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ChatInboxScreen()),
                      );
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            person: person,
                            peerUserId: person.reportedBy,
                            peerUserName: reporterDisplayName,
                            peerUserPhoto: reporterPhoto,
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.chat_bubble_rounded, size: 16, color: Color(0xFF2563EB)),
                  label: Text(
                    isMe ? 'My Leads' : 'Chat with Reporter',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),

                // 3. Report Sighting Button
                TextButton.icon(
                  onPressed: () {
                    ReportSightingDialog.show(context, person);
                  },
                  icon: const Icon(Icons.visibility_rounded, size: 16, color: Color(0xFF059669)),
                  label: const Text(
                    'I Saw Info',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF059669),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),

                // 4. AI Match Check
                TextButton.icon(
                  onPressed: _isCheckingAi ? null : _checkAiMatchForThisPost,
                  icon: _isCheckingAi
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF7C3AED)),
                        )
                      : const Icon(Icons.auto_awesome, size: 16, color: Color(0xFF7C3AED)),
                  label: const Text(
                    'AI Match',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF7C3AED),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),

                // 5. Generate Poster Button
                TextButton.icon(
                  onPressed: () => MissingPosterDialog.show(context, person),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16, color: Color(0xFFDC2626)),
                  label: const Text(
                    'Poster',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),

                // 6. Share Post Button
                TextButton.icon(
                  onPressed: _sharePost,
                  icon: const Icon(Icons.share_rounded, size: 16, color: Color(0xFF475569)),
                  label: const Text(
                    'Share',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF475569),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
