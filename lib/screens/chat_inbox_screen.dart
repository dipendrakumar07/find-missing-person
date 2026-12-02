import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/chat_message.dart';
import '../models/missing_person.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/missing_person_repository.dart';
import '../widgets/app_photo_view.dart';
import 'chat_screen.dart';

class ChatInboxScreen extends StatelessWidget {
  const ChatInboxScreen({super.key});

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('dd MMM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = AuthService().userId;
    final chatService = ChatService();
    final allReports = MissingPersonRepository().reports;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: const Text(
          'Private Messages & Leads',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F172A)),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<List<ChatConversation>>(
        stream: chatService.getUserConversations(currentUserId),
        builder: (context, snapshot) {
          final conversations = snapshot.data ?? [];

          if (conversations.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.mark_chat_unread_rounded, size: 44, color: Color(0xFF2563EB)),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Messages Yet',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'When you contact a reporter or volunteers send leads about cases you posted, conversations will appear here privately.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            itemCount: conversations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final conv = conversations[index];
              final matchingPerson = allReports.where((r) => r.id == conv.personId).firstOrNull;

              final bool isInitiator = conv.initiatorId == currentUserId;
              final String peerId = isInitiator
                  ? (conv.recipientId.isNotEmpty ? conv.recipientId : conv.reporterId)
                  : (conv.initiatorId.isNotEmpty ? conv.initiatorId : conv.participantId);
              final String peerName = isInitiator
                  ? (conv.recipientName.isNotEmpty ? conv.recipientName : conv.personName)
                  : (conv.initiatorName.isNotEmpty ? conv.initiatorName : conv.participantName);
              final String? peerPhoto = isInitiator
                  ? (conv.recipientPhotoUrl ?? conv.personPhotoUrl)
                  : (conv.initiatorPhotoUrl ?? conv.personPhotoUrl);

              final String badgeText;
              final Color badgeBg;
              final Color badgeFg;
              if (conv.requestStatus == 'declined') {
                badgeText = 'Declined';
                badgeBg = const Color(0xFFFEF2F2);
                badgeFg = const Color(0xFFDC2626);
              } else if (conv.requestStatus == 'pending') {
                if (isInitiator) {
                  badgeText = 'Pending (${conv.initiatorMessageCount}/3)';
                  badgeBg = const Color(0xFFF1F5F9);
                  badgeFg = const Color(0xFF475569);
                } else {
                  badgeText = 'New Request';
                  badgeBg = const Color(0xFFFFFBEB);
                  badgeFg = const Color(0xFFD97706);
                }
              } else {
                final isMyReport = conv.reporterId == currentUserId;
                badgeText = isMyReport ? 'My Report' : 'Connected';
                badgeBg = const Color(0xFFEFF6FF);
                badgeFg = const Color(0xFF1D4ED8);
              }

              return InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        person: matchingPerson,
                        peerUserId: peerId.isNotEmpty ? peerId : null,
                        peerUserName: peerName.isNotEmpty ? peerName : conv.personName,
                        peerUserPhoto: peerPhoto,
                        customChatId: conv.chatId,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (conv.requestStatus == 'pending' && !isInitiator)
                          ? const Color(0xFFFCD34D)
                          : const Color(0xFFE2E8F0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: AppPhotoView(
                            photoUrl: peerPhoto ?? conv.personPhotoUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    peerName.isNotEmpty ? peerName : conv.personName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: badgeFg,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  _formatTime(conv.lastMessageTime),
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              conv.lastMessage,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF475569),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStartChatDialog(context),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_note_rounded, size: 20),
        label: const Text('New Message', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _showStartChatDialog(BuildContext context) {
    final allReports = MissingPersonRepository().reports;
    final currentUserId = AuthService().userId;

    // Unique reporters from recent cases
    final Map<String, MissingPerson> uniqueReporters = {};
    for (final report in allReports) {
      if (report.reportedBy != null &&
          report.reportedBy!.isNotEmpty &&
          report.reportedBy != currentUserId) {
        uniqueReporters.putIfAbsent(report.reportedBy!, () => report);
      }
    }

    final reporterList = uniqueReporters.values.toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
              const SizedBox(height: 16),
              const Text(
                'Start a Private Chat',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Connect directly with verified reporters and search volunteers.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              if (reporterList.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  alignment: Alignment.center,
                  child: const Text(
                    'No active volunteers to display yet. You can message any reporter directly from their post or profile.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.45),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: reporterList.length,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (ctx, i) {
                      final item = reporterList[i];
                      final name = (item.reporterName != null && item.reporterName!.isNotEmpty)
                          ? item.reporterName!
                          : 'Volunteer #${item.reportedBy!.substring(0, item.reportedBy!.length >= 6 ? 6 : item.reportedBy!.length).toUpperCase()}';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFEFF6FF),
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'V',
                            style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text('Reported case: ${item.fullName}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        trailing: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF2563EB)),
                        onTap: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen.direct(
                                peerUserId: item.reportedBy!,
                                peerUserName: name,
                                peerUserPhoto: item.reporterPhoto,
                                relatedPerson: item,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
