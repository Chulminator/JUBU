import 'package:cloud_firestore/cloud_firestore.dart';

import '../../notifications/services/notification_service.dart';

/// One chat message in a thread.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime createdAt;

  factory ChatMessage.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Object? created = data['createdAt'];
    return ChatMessage(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
    );
  }
}

/// Inbox row for a chat the current user participates in.
class ChatThreadSummary {
  const ChatThreadSummary({
    required this.chatId,
    required this.peerId,
    required this.peerName,
    required this.lastMessage,
    required this.updatedAt,
    required this.unread,
  });

  final String chatId;
  final String peerId;
  final String peerName;
  final String lastMessage;
  final DateTime updatedAt;
  final bool unread;
}

/// Firestore chats: `chats/{chatId}` + `messages` subcollection.
class MessageService {
  MessageService._();

  static final MessageService instance = MessageService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _chats =>
      _db.collection('chats');

  /// Stable id for a 1:1 chat (order-independent).
  String chatIdFor(String uidA, String uidB) {
    final List<String> ids = <String>[uidA, uidB]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Stream<List<ChatMessage>> watchMessages(String chatId) {
    return _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(ChatMessage.fromFirestore).toList(growable: false),
        );
  }

  Stream<List<ChatThreadSummary>> watchInbox(String myUid) {
    return _chats
        .where('participantIds', arrayContains: myUid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      final List<ChatThreadSummary> list = snap.docs.map((doc) {
        final Map<String, dynamic> data = doc.data();
        final List<String> participants =
            (data['participantIds'] as List<dynamic>?)
                    ?.map((dynamic e) => e.toString())
                    .toList() ??
                const <String>[];
        final String peerId = participants.firstWhere(
          (String id) => id != myUid,
          orElse: () => '',
        );
        final Object? updated = data['updatedAt'];
        final List<String> unreadBy = _stringList(data['unreadBy']);
        final List<String> seenBy = _stringList(data['seenBy']);
        final String lastSender = data['lastSenderId'] as String? ?? '';
        final bool unread = unreadBy.contains(myUid) ||
            (lastSender.isNotEmpty &&
                lastSender != myUid &&
                !seenBy.contains(myUid));
        return ChatThreadSummary(
          chatId: doc.id,
          peerId: peerId,
          peerName: data['peerNames'] is Map
              ? ((data['peerNames'] as Map)[peerId]?.toString() ?? 'Cook')
              : 'Cook',
          lastMessage: data['lastMessage'] as String? ?? '',
          updatedAt:
              updated is Timestamp ? updated.toDate() : DateTime.now(),
          unread: unread,
        );
      }).toList();
      list.sort(
        (ChatThreadSummary a, ChatThreadSummary b) =>
            b.updatedAt.compareTo(a.updatedAt),
      );
      return list;
    });
  }

  List<String> _stringList(Object? raw) {
    if (raw is! List) {
      return const <String>[];
    }
    return raw.map((dynamic e) => e.toString()).toList();
  }

  /// Chats whose latest message is still unread by [myUid].
  Stream<int> watchUnreadCount(String myUid) {
    if (myUid.isEmpty) {
      return Stream<int>.value(0);
    }
    return watchInbox(myUid).map(
      (List<ChatThreadSummary> list) =>
          list.where((ChatThreadSummary thread) => thread.unread).length,
    );
  }

  /// Clears the badge for this chat. Safe if the chat doc does not exist yet.
  Future<void> markRead({
    required String myUid,
    required String peerId,
  }) async {
    if (myUid.isEmpty || peerId.isEmpty) {
      return;
    }
    try {
      await _chats.doc(chatIdFor(myUid, peerId)).update(<String, dynamic>{
        'unreadBy': FieldValue.arrayRemove(<String>[myUid]),
        'seenBy': FieldValue.arrayUnion(<String>[myUid]),
      });
    } catch (_) {}
  }

  /// Creates/updates the chat doc and appends a message.
  Future<void> sendMessage({
    required String myUid,
    required String myName,
    required String peerId,
    required String peerName,
    required String text,
  }) async {
    final String clean = text.trim();
    if (clean.isEmpty || myUid.isEmpty || peerId.isEmpty) {
      return;
    }
    final String chatId = chatIdFor(myUid, peerId);
    final DocumentReference<Map<String, dynamic>> chatRef = _chats.doc(chatId);
    final Timestamp now = Timestamp.now();

    await chatRef.set(
      <String, dynamic>{
        'participantIds': <String>[myUid, peerId]..sort(),
        'peerNames': <String, String>{
          myUid: myName,
          peerId: peerName,
        },
        'lastMessage': clean,
        'updatedAt': now,
        'lastSenderId': myUid,
        'unreadBy': <String>[peerId],
        'seenBy': <String>[myUid],
      },
      SetOptions(merge: true),
    );

    await chatRef.collection('messages').add(<String, dynamic>{
      'senderId': myUid,
      'text': clean,
      'createdAt': now,
    });

    try {
      await NotificationService.instance.createMessage(
        recipientUid: peerId,
        actorId: myUid,
        actorUsername: myName,
        preview: clean,
      );
    } catch (_) {}
  }
}
