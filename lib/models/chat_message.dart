import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool isReporter;
  final String? quickTag;

  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.isReporter,
    this.quickTag,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': Timestamp.fromDate(timestamp),
      'isReporter': isReporter,
      'quickTag': quickTag,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      return DateTime.now();
    }

    return ChatMessage(
      id: docId,
      chatId: (map['chatId'] ?? '').toString(),
      senderId: (map['senderId'] ?? '').toString(),
      senderName: (map['senderName'] ?? 'Community Volunteer').toString(),
      text: (map['text'] ?? '').toString(),
      timestamp: parseDate(map['timestamp']),
      isReporter: map['isReporter'] ?? false,
      quickTag: map['quickTag'],
    );
  }
}

class ChatConversation {
  final String chatId;
  final String personId;
  final String personName;
  final String? personPhotoUrl;
  final String reporterId;
  final String participantId;
  final String participantName;
  final String initiatorId;
  final String initiatorName;
  final String? initiatorPhotoUrl;
  final String recipientId;
  final String recipientName;
  final String? recipientPhotoUrl;
  final List<String> participants;
  final String requestStatus; // 'pending', 'accepted', 'declined'
  final int initiatorMessageCount;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool isClosed;

  const ChatConversation({
    required this.chatId,
    required this.personId,
    required this.personName,
    this.personPhotoUrl,
    required this.reporterId,
    required this.participantId,
    required this.participantName,
    this.initiatorId = '',
    this.initiatorName = '',
    this.initiatorPhotoUrl,
    this.recipientId = '',
    this.recipientName = '',
    this.recipientPhotoUrl,
    this.participants = const [],
    this.requestStatus = 'pending',
    this.initiatorMessageCount = 0,
    required this.lastMessage,
    required this.lastMessageTime,
    this.isClosed = false,
  });

  ChatConversation copyWith({
    String? chatId,
    String? personId,
    String? personName,
    String? personPhotoUrl,
    String? reporterId,
    String? participantId,
    String? participantName,
    String? initiatorId,
    String? initiatorName,
    String? initiatorPhotoUrl,
    String? recipientId,
    String? recipientName,
    String? recipientPhotoUrl,
    List<String>? participants,
    String? requestStatus,
    int? initiatorMessageCount,
    String? lastMessage,
    DateTime? lastMessageTime,
    bool? isClosed,
  }) {
    return ChatConversation(
      chatId: chatId ?? this.chatId,
      personId: personId ?? this.personId,
      personName: personName ?? this.personName,
      personPhotoUrl: personPhotoUrl ?? this.personPhotoUrl,
      reporterId: reporterId ?? this.reporterId,
      participantId: participantId ?? this.participantId,
      participantName: participantName ?? this.participantName,
      initiatorId: initiatorId ?? this.initiatorId,
      initiatorName: initiatorName ?? this.initiatorName,
      initiatorPhotoUrl: initiatorPhotoUrl ?? this.initiatorPhotoUrl,
      recipientId: recipientId ?? this.recipientId,
      recipientName: recipientName ?? this.recipientName,
      recipientPhotoUrl: recipientPhotoUrl ?? this.recipientPhotoUrl,
      participants: participants ?? this.participants,
      requestStatus: requestStatus ?? this.requestStatus,
      initiatorMessageCount: initiatorMessageCount ?? this.initiatorMessageCount,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      isClosed: isClosed ?? this.isClosed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'chatId': chatId,
      'personId': personId,
      'personName': personName,
      'personPhotoUrl': personPhotoUrl,
      'reporterId': reporterId,
      'participantId': participantId,
      'participantName': participantName,
      'initiatorId': initiatorId,
      'initiatorName': initiatorName,
      'initiatorPhotoUrl': initiatorPhotoUrl,
      'recipientId': recipientId,
      'recipientName': recipientName,
      'recipientPhotoUrl': recipientPhotoUrl,
      'participants': participants,
      'requestStatus': requestStatus,
      'initiatorMessageCount': initiatorMessageCount,
      'lastMessage': lastMessage,
      'lastMessageTime': Timestamp.fromDate(lastMessageTime),
      'isClosed': isClosed,
    };
  }

  factory ChatConversation.fromMap(Map<String, dynamic> map, String id) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      return DateTime.now();
    }

    final reporterId = (map['reporterId'] ?? '').toString();
    final participantId = (map['participantId'] ?? '').toString();
    final initiatorId = (map['initiatorId'] ?? participantId).toString();
    final recipientId = (map['recipientId'] ?? reporterId).toString();

    final rawParticipants = map['participants'];
    final List<String> parsedParticipants = rawParticipants is List
        ? rawParticipants.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>{
            if (reporterId.isNotEmpty) reporterId,
            if (participantId.isNotEmpty) participantId,
            if (initiatorId.isNotEmpty) initiatorId,
            if (recipientId.isNotEmpty) recipientId,
          }.toList();

    // Backward compatibility: legacy documents created before requestStatus existed
    // default to 'accepted', whereas explicit values ('pending'/'accepted'/'declined') are preserved.
    final rawStatus = map['requestStatus']?.toString();
    final effectiveStatus = (rawStatus != null && rawStatus.isNotEmpty)
        ? rawStatus
        : (map.containsKey('initiatorId') ? 'pending' : 'accepted');

    return ChatConversation(
      chatId: id,
      personId: (map['personId'] ?? '').toString(),
      personName: (map['personName'] ?? 'Missing Person Case').toString(),
      personPhotoUrl: map['personPhotoUrl'],
      reporterId: reporterId,
      participantId: participantId,
      participantName: (map['participantName'] ?? 'Community Member').toString(),
      initiatorId: initiatorId,
      initiatorName: (map['initiatorName'] ?? map['participantName'] ?? 'Community Member').toString(),
      initiatorPhotoUrl: map['initiatorPhotoUrl'],
      recipientId: recipientId,
      recipientName: (map['recipientName'] ?? map['personName'] ?? 'Community Member').toString(),
      recipientPhotoUrl: map['recipientPhotoUrl'] ?? map['personPhotoUrl'],
      participants: parsedParticipants,
      requestStatus: effectiveStatus,
      initiatorMessageCount: (map['initiatorMessageCount'] as num?)?.toInt() ?? 0,
      lastMessage: (map['lastMessage'] ?? '').toString(),
      lastMessageTime: parseDate(map['lastMessageTime']),
      isClosed: map['isClosed'] ?? false,
    );
  }
}

/// Resolved request-privacy state for a conversation.
class ChatPrivacyState {
  final String initiatorId;
  final String requestStatus; // 'pending', 'accepted', 'declined'
  final bool isInitiator;
  final int initiatorSentCount;
  final int remainingMessages;
  final bool canSendMessage;

  const ChatPrivacyState({
    required this.initiatorId,
    required this.requestStatus,
    required this.isInitiator,
    required this.initiatorSentCount,
    required this.remainingMessages,
    required this.canSendMessage,
  });
}

/// Shared single-source-of-truth policy enforcing the 3-message request cap
/// until the recipient accepts and replies.
class ChatPrivacyPolicy {
  static const int maxUnacceptedMessages = 3;

  static ChatPrivacyState resolve({
    required ChatConversation? conversation,
    required List<ChatMessage> messages,
    required String currentUserId,
  }) {
    final String effectiveInitiatorId =
        (conversation != null && conversation.initiatorId.isNotEmpty)
            ? conversation.initiatorId
            : (messages.isNotEmpty ? messages.first.senderId : currentUserId);

    final bool recipientHasReplied =
        messages.any((m) => m.senderId != effectiveInitiatorId);

    final String effectiveStatus;
    if (conversation?.requestStatus == 'declined') {
      effectiveStatus = 'declined';
    } else if (conversation?.requestStatus == 'accepted' || recipientHasReplied) {
      effectiveStatus = 'accepted';
    } else if (conversation != null &&
        conversation.initiatorId.isEmpty &&
        messages.isEmpty) {
      effectiveStatus = 'accepted';
    } else {
      effectiveStatus = 'pending';
    }

    final bool isInitiator =
        (messages.isEmpty && (conversation == null || conversation.initiatorId.isEmpty))
            ? true
            : (currentUserId == effectiveInitiatorId);

    int initiatorSentCount =
        messages.where((m) => m.senderId == effectiveInitiatorId).length;
    if (messages.isEmpty &&
        conversation != null &&
        conversation.initiatorMessageCount > initiatorSentCount) {
      initiatorSentCount = conversation.initiatorMessageCount;
    }

    final int remaining = (maxUnacceptedMessages - initiatorSentCount)
        .clamp(0, maxUnacceptedMessages);

    final bool canSend = effectiveStatus == 'accepted' ||
        (effectiveStatus == 'pending' && isInitiator && remaining > 0);

    return ChatPrivacyState(
      initiatorId: effectiveInitiatorId,
      requestStatus: effectiveStatus,
      isInitiator: isInitiator,
      initiatorSentCount: initiatorSentCount,
      remainingMessages: remaining,
      canSendMessage: canSend,
    );
  }
}
