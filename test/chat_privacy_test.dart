import 'package:flutter_test/flutter_test.dart';
import 'package:find_missing_person/models/chat_message.dart';

ChatMessage _msg(String id, String senderId, String text) {
  return ChatMessage(
    id: id,
    chatId: 'direct_u1_u2',
    senderId: senderId,
    senderName: senderId,
    text: text,
    timestamp: DateTime(2026, 12, 2, 10, 0),
    isReporter: false,
  );
}

ChatConversation _conv({
  required String initiatorId,
  required String recipientId,
  required String requestStatus,
  required int count,
}) {
  return ChatConversation(
    chatId: 'direct_u1_u2',
    personId: 'direct',
    personName: 'Direct Chat',
    reporterId: recipientId,
    participantId: initiatorId,
    participantName: 'User One',
    initiatorId: initiatorId,
    initiatorName: 'User One',
    recipientId: recipientId,
    recipientName: 'User Two',
    participants: [initiatorId, recipientId],
    requestStatus: requestStatus,
    initiatorMessageCount: count,
    lastMessage: 'hello',
    lastMessageTime: DateTime(2026, 12, 2, 10, 0),
  );
}

void main() {
  group('ChatPrivacyPolicy', () {
    test('allows up to 3 messages from initiator before acceptance', () {
      // 0 messages sent
      final s0 = ChatPrivacyPolicy.resolve(
        conversation: null,
        messages: const [],
        currentUserId: 'u1',
      );
      expect(s0.requestStatus, 'pending');
      expect(s0.isInitiator, isTrue);
      expect(s0.remainingMessages, 3);
      expect(s0.canSendMessage, isTrue);

      // 2 messages sent
      final conv2 = _conv(
        initiatorId: 'u1',
        recipientId: 'u2',
        requestStatus: 'pending',
        count: 2,
      );
      final msgs2 = [_msg('m1', 'u1', 'Hi'), _msg('m2', 'u1', 'Please see')];
      final s2 = ChatPrivacyPolicy.resolve(
        conversation: conv2,
        messages: msgs2,
        currentUserId: 'u1',
      );
      expect(s2.requestStatus, 'pending');
      expect(s2.initiatorSentCount, 2);
      expect(s2.remainingMessages, 1);
      expect(s2.canSendMessage, isTrue);

      // 3 messages sent -> initiator is locked!
      final conv3 = conv2.copyWith(initiatorMessageCount: 3);
      final msgs3 = [...msgs2, _msg('m3', 'u1', 'Urgent')];
      final s3 = ChatPrivacyPolicy.resolve(
        conversation: conv3,
        messages: msgs3,
        currentUserId: 'u1',
      );
      expect(s3.requestStatus, 'pending');
      expect(s3.initiatorSentCount, 3);
      expect(s3.remainingMessages, 0);
      expect(s3.canSendMessage, isFalse);
    });

    test('recipient cannot send freely until accepting pending request', () {
      final conv = _conv(
        initiatorId: 'u1',
        recipientId: 'u2',
        requestStatus: 'pending',
        count: 1,
      );
      final msgs = [_msg('m1', 'u1', 'Hi')];

      final rState = ChatPrivacyPolicy.resolve(
        conversation: conv,
        messages: msgs,
        currentUserId: 'u2',
      );
      expect(rState.isInitiator, isFalse);
      expect(rState.requestStatus, 'pending');
      expect(rState.canSendMessage, isFalse);
    });

    test('recipient accepting OR replying unlocks unlimited chat for both users', () {
      final acceptedConv = _conv(
        initiatorId: 'u1',
        recipientId: 'u2',
        requestStatus: 'accepted',
        count: 3,
      );
      final msgs3 = [
        _msg('m1', 'u1', '1'),
        _msg('m2', 'u1', '2'),
        _msg('m3', 'u1', '3'),
      ];

      final u1Accepted = ChatPrivacyPolicy.resolve(
        conversation: acceptedConv,
        messages: msgs3,
        currentUserId: 'u1',
      );
      final u2Accepted = ChatPrivacyPolicy.resolve(
        conversation: acceptedConv,
        messages: msgs3,
        currentUserId: 'u2',
      );
      expect(u1Accepted.requestStatus, 'accepted');
      expect(u1Accepted.canSendMessage, isTrue);
      expect(u2Accepted.requestStatus, 'accepted');
      expect(u2Accepted.canSendMessage, isTrue);

      // Auto-accept when recipient message exists even if doc was pending
      final pendingWithReply = _conv(
        initiatorId: 'u1',
        recipientId: 'u2',
        requestStatus: 'pending',
        count: 3,
      );
      final msgsWithReply = [...msgs3, _msg('m4', 'u2', 'Yes tell me')];
      final u1AfterReply = ChatPrivacyPolicy.resolve(
        conversation: pendingWithReply,
        messages: msgsWithReply,
        currentUserId: 'u1',
      );
      expect(u1AfterReply.requestStatus, 'accepted');
      expect(u1AfterReply.canSendMessage, isTrue);
    });

    test('declined chat blocks both users from sending further messages', () {
      final declinedConv = _conv(
        initiatorId: 'u1',
        recipientId: 'u2',
        requestStatus: 'declined',
        count: 2,
      );
      final msgs = [_msg('m1', 'u1', '1'), _msg('m2', 'u1', '2')];

      final u1 = ChatPrivacyPolicy.resolve(
        conversation: declinedConv,
        messages: msgs,
        currentUserId: 'u1',
      );
      final u2 = ChatPrivacyPolicy.resolve(
        conversation: declinedConv,
        messages: msgs,
        currentUserId: 'u2',
      );
      expect(u1.requestStatus, 'declined');
      expect(u1.canSendMessage, isFalse);
      expect(u2.requestStatus, 'declined');
      expect(u2.canSendMessage, isFalse);
    });
  });
}
