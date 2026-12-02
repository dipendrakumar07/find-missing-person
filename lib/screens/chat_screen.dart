import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/chat_message.dart';
import '../models/missing_person.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../widgets/app_photo_view.dart';
import 'login_screen.dart';
import 'person_detail_screen.dart';
import 'public_profile_screen.dart';

class ChatScreen extends StatefulWidget {
  final MissingPerson? person;
  final String? peerUserId;
  final String? peerUserName;
  final String? peerUserPhoto;
  final String? customChatId;

  const ChatScreen({
    super.key,
    this.person,
    this.peerUserId,
    this.peerUserName,
    this.peerUserPhoto,
    this.customChatId,
  });

  const ChatScreen.direct({
    super.key,
    required this.peerUserId,
    required this.peerUserName,
    this.peerUserPhoto,
    MissingPerson? relatedPerson,
    this.customChatId,
  }) : person = relatedPerson;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  final ChatService _chatService = ChatService();

  late final String _chatId;
  bool _isRespondingToRequest = false;
  final List<String> _quickLeadChips = [
    '📍 Spotted near...',
    '🕒 Seen around 1-2 hours ago',
    '👮 Informed local police 112',
    '👕 Wearing similar clothes',
    '❓ Is this case still active?',
  ];

  @override
  void initState() {
    super.initState();
    final currentUserId = AuthService().userId.isNotEmpty
        ? AuthService().userId
        : 'guest_${DateTime.now().millisecondsSinceEpoch}';

    if (widget.customChatId != null && widget.customChatId!.isNotEmpty) {
      _chatId = widget.customChatId!;
    } else if (widget.peerUserId != null && widget.peerUserId!.isNotEmpty) {
      _chatId = _chatService.getDirectChatId(currentUserId, widget.peerUserId!);
    } else if (widget.person != null) {
      _chatId = _chatService.getChatId(widget.person!.id, currentUserId);
    } else {
      _chatId = 'chat_general_$currentUserId';
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 60,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage({String? predefinedText}) async {
    // 1. Mandatory Account Verification Check (No unauthenticated anonymous senders)
    if (!AuthService().isLoggedIn || AuthService().isGuest) {
      _showAuthRequiredDialog();
      return;
    }

    final text = predefinedText ?? _textController.text;
    if (text.trim().isEmpty) return;

    // 2. Automated Anti-Extortion & 3-Message Privacy Limit Evaluation
    final result = await _chatService.sendMessage(
      chatId: _chatId,
      person: widget.person,
      peerUserId: widget.peerUserId,
      peerUserName: widget.peerUserName,
      peerUserPhoto: widget.peerUserPhoto,
      text: text,
    );

    if (result.isBlocked) {
      if (!mounted) return;
      if (result.isLimitReached || result.isDeclined) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.warningMessage),
            backgroundColor: const Color(0xFFB45309),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        _showExtortionBlockedDialog(result.warningMessage);
      }
      return;
    }

    if (predefinedText == null) {
      _textController.clear();
    }

    Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
  }

  Future<void> _handleRequestDecision(bool accept) async {
    if (_isRespondingToRequest) return;
    setState(() => _isRespondingToRequest = true);
    try {
      await _chatService.respondToChatRequest(
        chatId: _chatId,
        accept: accept,
      );
      if (mounted && accept) {
        Future.delayed(const Duration(milliseconds: 120), () {
          if (mounted) _inputFocusNode.requestFocus();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isRespondingToRequest = false);
      }
    }
  }

  void _showAuthRequiredDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.verified_user_rounded, color: Color(0xFF2563EB)),
            SizedBox(width: 8),
            Text('Account Required', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'To protect families against extortion, ransom fraud, and false claims, you must be signed in with a verified account before sending private messages. All sender accounts are auditable by cyber safety administrators.',
          style: TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Sign In / Register'),
          ),
        ],
      ),
    );
  }

  void _showExtortionBlockedDialog(String warning) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 24),
            SizedBox(width: 8),
            Text(
              'Extortion / Scam Detected',
              style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
        ),
        content: Text(
          warning,
          style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF0F172A)),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('I Understand'),
          ),
        ],
      ),
    );
  }

  void _confirmReportExtortion() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.report_problem_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Report Extortion / Scam', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Is someone demanding money, ransom, or threatening you regarding this missing person?\n\n'
          'Tapping "Block & Report" will:\n'
          '• Immediately block this user from sending further messages\n'
          '• Forward chat transcripts and verified User ID to Cyber Safety administrators\n'
          '• Give you direct 1-tap call access to National Cyber Crime Cell (1930) and Police (112)',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await _chatService.reportExtortion(
                chatId: _chatId,
                suspectUserId: 'reported_participant',
                reason: 'Reporter flagged user for extortion / suspicious ransom demands',
                caseId: widget.person?.id ?? 'direct',
              );
              if (mounted) {
                _showReportSubmittedSuccess();
              }
            },
            icon: const Icon(Icons.shield_rounded, size: 16),
            label: const Text('Block & Report'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _showReportSubmittedSuccess() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF059669)),
            SizedBox(width: 8),
            Text('User Blocked & Reported', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'The user has been blocked. An official fraud incident has been registered.\n\n'
          'If you face immediate threats or ransom demands, contact emergency authorities immediately:',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse('tel:1930')),
            icon: const Icon(Icons.phone_in_talk_rounded, size: 16, color: Color(0xFF2563EB)),
            label: const Text('Call Cyber Crime 1930'),
          ),
          ElevatedButton.icon(
            onPressed: () => launchUrl(Uri.parse('tel:112')),
            icon: const Icon(Icons.emergency_rounded, size: 16),
            label: const Text('Call Police 112'),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final isBlocked = _chatService.isChatBlocked(_chatId);
    final currentUserId = AuthService().userId;

    return StreamBuilder<ChatConversation?>(
      stream: _chatService.getConversationStream(_chatId),
      builder: (context, convSnapshot) {
        final conv = convSnapshot.data ?? _chatService.getCachedConversation(_chatId);

        return StreamBuilder<List<ChatMessage>>(
          stream: _chatService.getMessagesStream(_chatId),
          builder: (context, msgSnapshot) {
            final messages = msgSnapshot.data ?? [];

            final privacy = ChatPrivacyPolicy.resolve(
              conversation: conv,
              messages: messages,
              currentUserId: currentUserId,
            );
            final String effectiveStatus = privacy.requestStatus;
            final bool isInitiator = privacy.isInitiator;
            final int initiatorSentCount = privacy.initiatorSentCount;
            final int remainingCount = privacy.remainingMessages;

            // Resolve display peer name & photo dynamically if opened from inbox
            String resolvedName = widget.peerUserName ?? '';
            if (resolvedName.isEmpty && conv != null) {
              if (currentUserId == conv.initiatorId && conv.recipientName.isNotEmpty) {
                resolvedName = conv.recipientName;
              } else if (currentUserId != conv.initiatorId && conv.initiatorName.isNotEmpty) {
                resolvedName = conv.initiatorName;
              }
            }
            final titleName = resolvedName.isNotEmpty
                ? resolvedName
                : (person != null ? person.fullName : 'Direct Message');

            String? resolvedPhoto = widget.peerUserPhoto;
            if ((resolvedPhoto == null || resolvedPhoto.isEmpty) && conv != null) {
              resolvedPhoto = currentUserId == conv.initiatorId
                  ? (conv.recipientPhotoUrl ?? conv.personPhotoUrl)
                  : (conv.initiatorPhotoUrl ?? conv.personPhotoUrl);
            }
            final titlePhoto = resolvedPhoto ?? person?.photoUrl;
            final titleSubtitle = person != null
                ? 'Case: ${person.fullName}'
                : (effectiveStatus == 'accepted'
                    ? 'Private Chat Connected'
                    : 'Protected Message Request');

            final bool canCompose = !isBlocked &&
                (effectiveStatus == 'accepted' ||
                    (effectiveStatus == 'pending' &&
                        isInitiator &&
                        remainingCount > 0));

            return Scaffold(
              backgroundColor: const Color(0xFFF8FAFC),
              appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 1,
                titleSpacing: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
                  onPressed: () => Navigator.pop(context),
                ),
                title: GestureDetector(
                  onTap: () {
                    if (person != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => PersonDetailScreen(personId: person.id)),
                      );
                    } else if (widget.peerUserId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PublicProfileScreen(
                            userId: widget.peerUserId!,
                            fallbackName: titleName,
                          ),
                        ),
                      );
                    }
                  },
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: AppPhotoView(
                            photoUrl: titlePhoto,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titleName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Row(
                              children: [
                                const Icon(Icons.shield_rounded, size: 11, color: Color(0xFF059669)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    titleSubtitle,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF059669),
                                      fontWeight: FontWeight.w600,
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
                    ],
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Report Extortion / Scam',
                    icon: const Icon(Icons.report_problem_rounded, color: Color(0xFFDC2626)),
                    onPressed: _confirmReportExtortion,
                  ),
                  if (person != null)
                    IconButton(
                      tooltip: 'View Case Profile',
                      icon: const Icon(Icons.info_outline_rounded, color: Color(0xFF2563EB)),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => PersonDetailScreen(personId: person.id)),
                        );
                      },
                    )
                  else if (widget.peerUserId != null)
                    IconButton(
                      tooltip: 'View Volunteer Profile',
                      icon: const Icon(Icons.account_circle_outlined, color: Color(0xFF7C3AED)),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PublicProfileScreen(
                              userId: widget.peerUserId!,
                              fallbackName: titleName,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
              body: Column(
                children: [
                  // 1. Prominent Anti-Extortion & Scam Advisory Card
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'ANTI-EXTORTION & SCAM SHIELD ACTIVE',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'NEVER send advance money, UPI, or ransoms. Real volunteers never demand fees. Demands for money are illegal and tracked by cyber authorities.',
                                style: TextStyle(fontSize: 10.5, color: Color(0xFF7F1D1D), height: 1.3),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: _confirmReportExtortion,
                                child: const Text(
                                  '🚨 Tap here to Block & Report Extortion / Scam to Police',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFDC2626),
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 1b. Privacy Request Status Strip
                  if (!isBlocked)
                    _buildPrivacyBanner(
                      effectiveStatus: effectiveStatus,
                      isInitiator: isInitiator,
                      sentCount: initiatorSentCount,
                      remainingCount: remainingCount,
                      peerName: titleName,
                      hasMessages: messages.isNotEmpty,
                    ),

                  // 2. Real-time Messages Stream
                  Expanded(
                    child: messages.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEFF6FF),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.verified_user_rounded, size: 36, color: Color(0xFF2563EB)),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Verified Private Channel',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'You can send up to 3 introductory messages. Once the recipient accepts and replies, both of you can chat freely without exposing phone numbers.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Builder(
                            builder: (context) {
                              WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
                              return ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                itemCount: messages.length,
                                itemBuilder: (context, index) {
                                  final msg = messages[index];
                                  final isMe = msg.senderId == currentUserId;
                                  return _buildMessageBubble(msg, isMe);
                                },
                              );
                            },
                          ),
                  ),

                  // 3. Quick Lead Chips Tray (only when user can compose)
                  if (canCompose)
                    Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _quickLeadChips.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final chipText = _quickLeadChips[index];
                          return ActionChip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            label: Text(
                              chipText,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155), fontWeight: FontWeight.w600),
                            ),
                            onPressed: () {
                              _textController.text = chipText;
                            },
                          );
                        },
                      ),
                    ),

                  // 4. Input Row or Privacy Gate Footer
                  if (isBlocked)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      color: const Color(0xFFFEF2F2),
                      child: const Text(
                        '🔒 This chat has been locked and reported to cybercrime administrators for suspicious activity.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    )
                  else if (effectiveStatus == 'declined')
                    _buildDeclinedBar(isInitiator: isInitiator)
                  else if (effectiveStatus == 'pending' && !isInitiator)
                    _buildRequestActionBar(
                      senderName: (conv != null && conv.initiatorName.isNotEmpty)
                          ? conv.initiatorName
                          : titleName,
                      sentCount: initiatorSentCount,
                    )
                  else if (effectiveStatus == 'pending' && isInitiator && remainingCount <= 0)
                    _buildLimitReachedBar(peerName: titleName)
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: const Color(0xFFE2E8F0).withOpacity(0.8))),
                      ),
                      child: SafeArea(
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: TextField(
                                  controller: _textController,
                                  focusNode: _inputFocusNode,
                                  textCapitalization: TextCapitalization.sentences,
                                  decoration: InputDecoration(
                                    hintText: (effectiveStatus == 'pending' && isInitiator)
                                        ? 'Message ($remainingCount/3 left until accepted)...'
                                        : 'Type a message (financial demands blocked)...',
                                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                                    border: InputBorder.none,
                                  ),
                                  onSubmitted: (_) => _sendMessage(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                                onPressed: () => _sendMessage(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPrivacyBanner({
    required String effectiveStatus,
    required bool isInitiator,
    required int sentCount,
    required int remainingCount,
    required String peerName,
    required bool hasMessages,
  }) {
    if (effectiveStatus == 'accepted') {
      if (!hasMessages) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Chat Accepted — Both members can now message freely.',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF065F46)),
              ),
            ),
          ],
        ),
      );
    }

    if (effectiveStatus == 'declined') {
      return const SizedBox.shrink();
    }

    // Pending state
    final String bannerText;
    if (!isInitiator) {
      bannerText =
          'Incoming Message Request ($sentCount message${sentCount == 1 ? '' : 's'}). Review and accept below to unlock replies.';
    } else if (sentCount == 0) {
      bannerText =
          'Privacy Limit: You can send up to 3 messages first. Unlimited chat unlocks when $peerName accepts & replies.';
    } else if (remainingCount > 0) {
      bannerText =
          'Request Pending ($sentCount/3 sent) • $remainingCount message${remainingCount == 1 ? '' : 's'} left until $peerName accepts.';
    } else {
      bannerText =
          '3/3 Request Messages Sent • Waiting for $peerName to accept and reply.';
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: remainingCount == 0 && isInitiator
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: remainingCount == 0 && isInitiator
              ? const Color(0xFFFDE68A)
              : const Color(0xFFBFDBFE),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_clock_rounded,
            size: 15,
            color: remainingCount == 0 && isInitiator
                ? const Color(0xFFD97706)
                : const Color(0xFF2563EB),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              bannerText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: remainingCount == 0 && isInitiator
                    ? const Color(0xFF92400E)
                    : const Color(0xFF1E40AF),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestActionBar({
    required String senderName,
    required int sentCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.mark_chat_unread_rounded, color: Color(0xFF2563EB), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Accept Chat Request from $senderName?',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'They sent $sentCount message${sentCount == 1 ? '' : 's'} (max 3 allowed before acceptance). Accept to reply and continue chatting privately.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isRespondingToRequest
                        ? null
                        : () => _handleRequestDecision(false),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Decline', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isRespondingToRequest
                        ? null
                        : () => _handleRequestDecision(true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isRespondingToRequest ? 'Accepting...' : 'Accept & Reply',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitReachedBar({required String peerName}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFBEB),
        border: Border(top: BorderSide(color: Color(0xFFFDE68A))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_rounded, color: Color(0xFFD97706), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '3-Message Privacy Limit Reached',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Waiting for $peerName to accept your request & reply before you can send more messages.',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F), height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeclinedBar({required bool isInitiator}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.block_rounded, size: 17, color: Color(0xFF64748B)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                isInitiator
                    ? 'Chat request was declined. You cannot send messages.'
                    : 'You declined this chat request.',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ),
            if (!isInitiator) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: _isRespondingToRequest
                    ? null
                    : () => _handleRequestDecision(true),
                child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isMe) {
    final timeStr = DateFormat('hh:mm a').format(msg.timestamp);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF2563EB) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          border: isMe ? null : Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_user_rounded, size: 12, color: Color(0xFF059669)),
                    const SizedBox(width: 4),
                    Text(
                      msg.senderName,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0369A1),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              msg.text,
              style: TextStyle(
                fontSize: 14,
                color: isMe ? Colors.white : const Color(0xFF0F172A),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: TextStyle(
                fontSize: 10,
                color: isMe ? Colors.white.withOpacity(0.7) : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
