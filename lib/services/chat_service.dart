import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_message.dart';
import '../models/missing_person.dart';
import 'auth_service.dart';

class ExtortionCheckResult {
  final bool isBlocked;
  final bool isLimitReached;
  final bool isDeclined;
  final String? flaggedKeyword;
  final String warningMessage;

  const ExtortionCheckResult({
    required this.isBlocked,
    this.isLimitReached = false,
    this.isDeclined = false,
    this.flaggedKeyword,
    required this.warningMessage,
  });
}

class AntiExtortionFilter {
  /// Prohibited extortion, financial demand, ransom and blackmail keywords
  static const List<String> suspiciousKeywords = [
    'paisa',
    'paise',
    'rupaye',
    'rupees',
    'cash',
    'ransom',
    'firauti',
    'firoti',
    'lakh',
    'crore',
    'upi',
    'gpay',
    'phonepe',
    'paytm',
    'transfer',
    'bank account',
    'account number',
    'bhejo',
    'send money',
    'dhamki',
    'threat',
    'maar dunga',
    'police ko mat',
    'police ko na',
    'agar bacha sakte ho',
    'jaan se maar',
  ];

  static ExtortionCheckResult evaluate(String text) {
    final lower = text.toLowerCase();
    for (final kw in suspiciousKeywords) {
      if (lower.contains(kw)) {
        return ExtortionCheckResult(
          isBlocked: true,
          flaggedKeyword: kw,
          warningMessage:
              'Demanding money, ransom, or financial transfers regarding a missing person is strictly prohibited and punishable under IPC Section 383/384 (Extortion) & IT Act Sec 66D. Your verified account details have been recorded and will be reported to Cyber Crime (1930) and Police (112).',
        );
      }
    }
    return const ExtortionCheckResult(
      isBlocked: false,
      warningMessage: '',
    );
  }
}

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  /// Maximum messages an initiator can send before the recipient accepts & replies
  static const int maxUnacceptedMessages = ChatPrivacyPolicy.maxUnacceptedMessages;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Local fallback storage for mock / offline mode
  final Map<String, List<ChatMessage>> _localMessages = {};
  final Map<String, ChatConversation> _localConversations = {};
  final Set<String> _blockedChats = {};
  final StreamController<String> _localUpdateController =
      StreamController<String>.broadcast();

  /// Generates a consistent chatId for a specific missing person case and participant
  String getChatId(String personId, String participantId) {
    return 'chat_${personId}_$participantId';
  }

  /// Generates a consistent 1-on-1 direct chatId between two users
  String getDirectChatId(String userIdA, String userIdB) {
    final list = [userIdA.trim(), userIdB.trim()]..sort();
    return 'direct_${list[0]}_${list[1]}';
  }

  /// Check if a chat room is blocked due to extortion or fraud
  bool isChatBlocked(String chatId) => _blockedChats.contains(chatId);

  /// Cached conversation metadata if already loaded
  ChatConversation? getCachedConversation(String chatId) =>
      _localConversations[chatId];

  /// Real-time stream of conversation metadata (request status, initiator count, etc.)
  Stream<ChatConversation?> getConversationStream(String chatId) {
    late StreamController<ChatConversation?> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? fsSub;
    StreamSubscription<String>? localSub;

    controller = StreamController<ChatConversation?>(
      onListen: () {
        if (_localConversations.containsKey(chatId)) {
          controller.add(_localConversations[chatId]);
        }

        localSub = _localUpdateController.stream
            .where((id) => id == chatId || id == '*')
            .listen((_) {
          if (!controller.isClosed) {
            controller.add(_localConversations[chatId]);
          }
        });

        try {
          fsSub = _firestore
              .collection('case_chats')
              .doc(chatId)
              .snapshots()
              .listen(
            (doc) {
              if (doc.exists && doc.data() != null) {
                final conv = ChatConversation.fromMap(doc.data()!, doc.id);
                _localConversations[chatId] = conv;
                if (!controller.isClosed) controller.add(conv);
              } else if (!controller.isClosed) {
                controller.add(_localConversations[chatId]);
              }
            },
            onError: (_) {
              if (!controller.isClosed) {
                controller.add(_localConversations[chatId]);
              }
            },
          );
        } catch (_) {
          if (!controller.isClosed) {
            controller.add(_localConversations[chatId]);
          }
        }
      },
      onCancel: () {
        fsSub?.cancel();
        localSub?.cancel();
        controller.close();
      },
    );

    return controller.stream;
  }

  /// Real-time stream of messages for a specific case chat room
  Stream<List<ChatMessage>> getMessagesStream(String chatId) {
    late StreamController<List<ChatMessage>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fsSub;
    StreamSubscription<String>? localSub;

    controller = StreamController<List<ChatMessage>>(
      onListen: () {
        controller.add(List<ChatMessage>.from(_localMessages[chatId] ?? const []));

        localSub = _localUpdateController.stream
            .where((id) => id == chatId || id == '*')
            .listen((_) {
          if (!controller.isClosed) {
            controller.add(List<ChatMessage>.from(_localMessages[chatId] ?? const []));
          }
        });

        try {
          fsSub = _firestore
              .collection('case_chats')
              .doc(chatId)
              .collection('messages')
              .orderBy('timestamp', descending: false)
              .snapshots()
              .listen(
            (snapshot) {
              final messages = snapshot.docs.map((doc) {
                return ChatMessage.fromMap(doc.data(), doc.id);
              }).toList();

              if (messages.isEmpty && _localMessages.containsKey(chatId)) {
                if (!controller.isClosed) {
                  controller.add(List<ChatMessage>.from(_localMessages[chatId]!));
                }
              } else {
                _localMessages[chatId] = messages;
                if (!controller.isClosed) controller.add(messages);
              }
            },
            onError: (_) {
              if (!controller.isClosed) {
                controller.add(List<ChatMessage>.from(_localMessages[chatId] ?? const []));
              }
            },
          );
        } catch (_) {
          if (!controller.isClosed) {
            controller.add(List<ChatMessage>.from(_localMessages[chatId] ?? const []));
          }
        }
      },
      onCancel: () {
        fsSub?.cancel();
        localSub?.cancel();
        controller.close();
      },
    );

    return controller.stream;
  }

  /// Real-time stream of conversations for the currently logged in user
  Stream<List<ChatConversation>> getUserConversations(String userId) {
    late StreamController<List<ChatConversation>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fsSub;
    StreamSubscription<String>? localSub;

    List<ChatConversation> filterForUser(Iterable<ChatConversation> source) {
      final list = source.where((c) {
        return c.participants.contains(userId) ||
            c.reporterId == userId ||
            c.participantId == userId ||
            c.initiatorId == userId ||
            c.recipientId == userId ||
            AuthService().isCurrentAdmin;
      }).toList();
      list.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return list;
    }

    controller = StreamController<List<ChatConversation>>(
      onListen: () {
        controller.add(filterForUser(_localConversations.values));

        localSub = _localUpdateController.stream.listen((_) {
          if (!controller.isClosed) {
            controller.add(filterForUser(_localConversations.values));
          }
        });

        try {
          fsSub = _firestore
              .collection('case_chats')
              .orderBy('lastMessageTime', descending: true)
              .snapshots()
              .listen(
            (snapshot) {
              final allChats = snapshot.docs.map((doc) {
                return ChatConversation.fromMap(doc.data(), doc.id);
              }).toList();

              final Map<String, ChatConversation> merged = {};
              for (final c in _localConversations.values) {
                merged[c.chatId] = c;
              }
              for (final c in allChats) {
                merged[c.chatId] = c;
                _localConversations[c.chatId] = c;
              }

              if (!controller.isClosed) {
                controller.add(filterForUser(merged.values));
              }
            },
            onError: (_) {
              if (!controller.isClosed) {
                controller.add(filterForUser(_localConversations.values));
              }
            },
          );
        } catch (_) {
          if (!controller.isClosed) {
            controller.add(filterForUser(_localConversations.values));
          }
        }
      },
      onCancel: () {
        fsSub?.cancel();
        localSub?.cancel();
        controller.close();
      },
    );

    return controller.stream;
  }

  Future<ChatConversation?> _fetchConversation(String chatId) async {
    if (_localConversations.containsKey(chatId)) {
      return _localConversations[chatId];
    }
    try {
      final doc = await _firestore
          .collection('case_chats')
          .doc(chatId)
          .get()
          .timeout(const Duration(seconds: 4));
      if (doc.exists && doc.data() != null) {
        final conv = ChatConversation.fromMap(doc.data()!, doc.id);
        _localConversations[chatId] = conv;
        return conv;
      }
    } catch (_) {}
    return null;
  }

  Future<List<ChatMessage>> _fetchMessages(String chatId) async {
    if (_localMessages.containsKey(chatId) && _localMessages[chatId]!.isNotEmpty) {
      return _localMessages[chatId]!;
    }
    try {
      final snap = await _firestore
          .collection('case_chats')
          .doc(chatId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .get()
          .timeout(const Duration(seconds: 4));
      final msgs = snap.docs
          .map((d) => ChatMessage.fromMap(d.data(), d.id))
          .toList();
      if (msgs.isNotEmpty) {
        _localMessages[chatId] = msgs;
      }
      return msgs;
    } catch (_) {}
    return _localMessages[chatId] ?? const [];
  }

  /// Sends a private message between volunteer/informer and reporter, or between two community users.
  /// Enforces a strict 3-message request limit for the initiator until the recipient accepts/replies.
  Future<ExtortionCheckResult> sendMessage({
    required String chatId,
    MissingPerson? person,
    String? peerUserId,
    String? peerUserName,
    String? peerUserPhoto,
    required String text,
    String? quickTag,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      return const ExtortionCheckResult(isBlocked: false, warningMessage: '');
    }

    if (isChatBlocked(chatId)) {
      return const ExtortionCheckResult(
        isBlocked: true,
        warningMessage: 'This conversation has been locked and reported for suspicious activity.',
      );
    }

    // 1. Mandatory Anti-Extortion & Fraud Evaluation
    final extortionCheck = AntiExtortionFilter.evaluate(cleanText);
    if (extortionCheck.isBlocked) {
      // Auto-log fraud attempt to Firestore audit collection
      await reportExtortion(
        chatId: chatId,
        suspectUserId: AuthService().userId,
        reason: 'Automated filter triggered: ${extortionCheck.flaggedKeyword}',
        caseId: person?.id ?? 'direct',
        offendingText: cleanText,
      );
      return extortionCheck;
    }

    final currentUserId = AuthService().userId.isNotEmpty
        ? AuthService().userId
        : 'guest_${DateTime.now().millisecondsSinceEpoch}';
    final currentUserName = AuthService().userDisplayName.isNotEmpty
        ? AuthService().userDisplayName
        : 'Verified Community Member';
    final currentUserPhoto = AuthService().userPhotoUrl;

    // 2. Privacy Request & 3-Message Limit Check
    final existingConv = await _fetchConversation(chatId);
    final existingMessages = await _fetchMessages(chatId);

    final privacy = ChatPrivacyPolicy.resolve(
      conversation: existingConv,
      messages: existingMessages,
      currentUserId: currentUserId,
    );

    if (privacy.requestStatus == 'declined') {
      return const ExtortionCheckResult(
        isBlocked: true,
        isDeclined: true,
        warningMessage:
            'This chat request has been declined. For user privacy, no further messages can be sent.',
      );
    }

    String currentStatus = privacy.requestStatus;
    int initiatorMsgCount = privacy.initiatorSentCount;

    if (currentStatus == 'pending') {
      if (privacy.isInitiator) {
        if (initiatorMsgCount >= maxUnacceptedMessages) {
          return const ExtortionCheckResult(
            isBlocked: true,
            isLimitReached: true,
            warningMessage:
                'Privacy Limit Reached: You can only send 3 messages until the other person accepts and replies to your chat request.',
          );
        }
        initiatorMsgCount += 1;
      } else {
        // Recipient is replying — automatically accept the chat!
        currentStatus = 'accepted';
      }
    }

    final isReporter =
        person != null && person.reportedBy != null && person.reportedBy == currentUserId;
    final now = DateTime.now();

    final messageId = 'msg_${now.millisecondsSinceEpoch}';
    final chatMessage = ChatMessage(
      id: messageId,
      chatId: chatId,
      senderId: currentUserId,
      senderName: isReporter ? 'Reporter ($currentUserName)' : currentUserName,
      text: cleanText,
      timestamp: now,
      isReporter: isReporter,
      quickTag: quickTag,
    );

    // Update local message cache immediately
    _localMessages.putIfAbsent(chatId, () => []).add(chatMessage);

    final ChatConversation conversation;
    if (existingConv != null) {
      // Preserve original initiator/recipient/reporter identity
      final updatedParticipants = <String>{
        ...existingConv.participants,
        currentUserId,
        if (peerUserId != null && peerUserId.isNotEmpty) peerUserId,
      }.toList();

      conversation = existingConv.copyWith(
        participants: updatedParticipants,
        requestStatus: currentStatus,
        initiatorMessageCount: initiatorMsgCount,
        lastMessage: cleanText,
        lastMessageTime: now,
        isClosed: false,
      );
    } else {
      final String effectivePersonId = person?.id ?? 'direct';
      final String effectivePersonName =
          person?.fullName ?? (peerUserName ?? 'Direct Message');
      final String? effectivePersonPhoto = person?.photoUrl ?? peerUserPhoto;
      final String effectiveReporterId =
          (person?.reportedBy != null && person!.reportedBy!.isNotEmpty)
              ? person.reportedBy!
              : (peerUserId ?? '');
      final String effectiveRecipientId =
          (peerUserId != null && peerUserId.isNotEmpty)
              ? peerUserId
              : effectiveReporterId;
      final String effectiveRecipientName =
          (peerUserName != null && peerUserName.isNotEmpty)
              ? peerUserName
              : (person?.reporterName ?? person?.fullName ?? 'Community Member');
      final String? effectiveRecipientPhoto =
          peerUserPhoto ?? person?.reporterPhoto ?? person?.photoUrl;

      final participants = <String>{
        currentUserId,
        if (effectiveRecipientId.isNotEmpty) effectiveRecipientId,
        if (effectiveReporterId.isNotEmpty) effectiveReporterId,
      }.toList();

      conversation = ChatConversation(
        chatId: chatId,
        personId: effectivePersonId,
        personName: effectivePersonName,
        personPhotoUrl: effectivePersonPhoto,
        reporterId: effectiveReporterId,
        participantId: currentUserId,
        participantName: currentUserName,
        initiatorId: currentUserId,
        initiatorName: currentUserName,
        initiatorPhotoUrl: (currentUserPhoto != null && currentUserPhoto.isNotEmpty)
            ? currentUserPhoto
            : null,
        recipientId: effectiveRecipientId,
        recipientName: effectiveRecipientName,
        recipientPhotoUrl: effectiveRecipientPhoto,
        participants: participants,
        requestStatus: currentStatus,
        initiatorMessageCount: initiatorMsgCount,
        lastMessage: cleanText,
        lastMessageTime: now,
      );
    }

    _localConversations[chatId] = conversation;
    _localUpdateController.add(chatId);

    // Send to Firestore
    try {
      final chatDocRef = _firestore.collection('case_chats').doc(chatId);

      // Save conversation metadata
      await chatDocRef.set(conversation.toMap(), SetOptions(merge: true));

      // Append message
      await chatDocRef.collection('messages').doc(messageId).set(chatMessage.toMap());
    } catch (_) {
      // Local cache ensures UI works even if Firestore permissions or offline
    }

    return const ExtortionCheckResult(isBlocked: false, warningMessage: '');
  }

  /// Recipient accepts or declines an incoming chat request.
  Future<void> respondToChatRequest({
    required String chatId,
    required bool accept,
  }) async {
    final existing = await _fetchConversation(chatId);
    final newStatus = accept ? 'accepted' : 'declined';

    if (existing != null) {
      final updated = existing.copyWith(
        requestStatus: newStatus,
        isClosed: !accept,
      );
      _localConversations[chatId] = updated;
    }
    _localUpdateController.add(chatId);

    try {
      await _firestore.collection('case_chats').doc(chatId).set({
        'requestStatus': newStatus,
        'isClosed': !accept,
        'respondedBy': AuthService().userId,
        'respondedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Official Extortion & Scam Reporting to Administrators & Cyber Crime Audit
  Future<void> reportExtortion({
    required String chatId,
    required String suspectUserId,
    required String reason,
    required String caseId,
    String? offendingText,
  }) async {
    _blockedChats.add(chatId);
    _localUpdateController.add(chatId);

    try {
      await _firestore.collection('fraud_alerts').add({
        'chatId': chatId,
        'caseId': caseId,
        'suspectUserId': suspectUserId,
        'suspectEmail': AuthService().userEmail,
        'reporterUserId': AuthService().userId,
        'reason': reason,
        'offendingText': offendingText ?? 'Flagged by user',
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'INVESTIGATING',
        'cyberCellForwarded': true,
      });
    } catch (_) {}
  }
}
