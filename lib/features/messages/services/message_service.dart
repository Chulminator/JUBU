import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../auth/models/user_model.dart';
import '../../auth/services/user_service.dart';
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

/// Either cook has blocked the other, so a message must not be sent.
class MessageNotAllowed implements Exception {
  const MessageNotAllowed();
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
          updatedAt: updated is Timestamp
              ? updated.toDate()
              : DateTime.fromMillisecondsSinceEpoch(0),
          unread: unread,
        );
      }).toList();
      list.sort(
        (ChatThreadSummary a, ChatThreadSummary b) =>
            b.updatedAt.compareTo(a.updatedAt),
      );
      return _oneThreadPerPerson(list);
    });
  }

  /// Same person can have more than one chat doc (older id order). Show one row.
  List<ChatThreadSummary> _oneThreadPerPerson(List<ChatThreadSummary> newestFirst) {
    final Map<String, ChatThreadSummary> byPeer = <String, ChatThreadSummary>{};
    for (final ChatThreadSummary thread in newestFirst) {
      final String key =
          thread.peerId.isEmpty ? thread.chatId : thread.peerId;
      final ChatThreadSummary? prev = byPeer[key];
      if (prev == null) {
        byPeer[key] = thread;
        continue;
      }
      final String name = (prev.peerName.isEmpty || prev.peerName == 'Cook') &&
              thread.peerName.isNotEmpty &&
              thread.peerName != 'Cook'
          ? thread.peerName
          : prev.peerName;
      if (name != prev.peerName || (thread.unread && !prev.unread)) {
        byPeer[key] = ChatThreadSummary(
          chatId: prev.chatId,
          peerId: prev.peerId.isEmpty ? thread.peerId : prev.peerId,
          peerName: name,
          lastMessage: prev.lastMessage,
          updatedAt: prev.updatedAt,
          unread: prev.unread || thread.unread,
        );
      }
    }
    return byPeer.values.toList(growable: false);
  }

  /// Messages from every chat doc with this person, as one thread.
  Stream<List<ChatMessage>> watchMessagesWithPeer(String myUid, String peerId) {
    if (myUid.isEmpty || peerId.isEmpty) {
      return Stream<List<ChatMessage>>.value(const <ChatMessage>[]);
    }
    return _chats.where('participantIds', arrayContains: myUid).snapshots().asyncExpand(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<String> ids = <String>[];
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
          final List<String> participants = _stringList(doc.data()['participantIds']);
          if (participants.contains(peerId)) {
            ids.add(doc.id);
          }
        }
        if (ids.isEmpty) {
          return Stream<List<ChatMessage>>.value(const <ChatMessage>[]);
        }
        return _mergeMessageStreams(ids);
      },
    );
  }

  Stream<List<ChatMessage>> _mergeMessageStreams(List<String> chatIds) {
    final StreamController<List<ChatMessage>> controller =
        StreamController<List<ChatMessage>>();
    final Map<String, List<ChatMessage>> byChat = <String, List<ChatMessage>>{};
    final List<StreamSubscription<List<ChatMessage>>> subs =
        <StreamSubscription<List<ChatMessage>>>[];

    void emit() {
      if (controller.isClosed) {
        return;
      }
      final Map<String, ChatMessage> unique = <String, ChatMessage>{};
      for (final List<ChatMessage> list in byChat.values) {
        for (final ChatMessage message in list) {
          unique[message.id] = message;
        }
      }
      final List<ChatMessage> all = unique.values.toList()
        ..sort((ChatMessage a, ChatMessage b) {
          final int byTime = a.createdAt.compareTo(b.createdAt);
          if (byTime != 0) {
            return byTime;
          }
          return a.id.compareTo(b.id);
        });
      controller.add(all);
    }

    controller.onCancel = () async {
      for (final StreamSubscription<List<ChatMessage>> sub in subs) {
        await sub.cancel();
      }
    };

    for (final String id in chatIds) {
      subs.add(
        watchMessages(id).listen(
          (List<ChatMessage> list) {
            byChat[id] = list;
            emit();
          },
          onError: (Object _) {
            byChat[id] = const <ChatMessage>[];
            emit();
          },
        ),
      );
    }
    return controller.stream;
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
      final QuerySnapshot<Map<String, dynamic>> snap = await _chats
          .where('participantIds', arrayContains: myUid)
          .get();
      final WriteBatch batch = _db.batch();
      var updates = 0;
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
        final List<String> participants =
            _stringList(doc.data()['participantIds']);
        if (!participants.contains(peerId)) {
          continue;
        }
        batch.update(doc.reference, <String, dynamic>{
          'unreadBy': FieldValue.arrayRemove(<String>[myUid]),
          'seenBy': FieldValue.arrayUnion(<String>[myUid]),
        });
        updates++;
      }
      if (updates > 0) {
        await batch.commit();
      }
    } catch (_) {}
    try {
      final Set<String> unreadPeers = await _unreadPeerIds(myUid);
      await NotificationService.instance.syncMessageAlerts(
        uid: myUid,
        unreadPeerIds: unreadPeers,
      );
    } catch (_) {}
  }

  Future<Set<String>> _unreadPeerIds(String myUid) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _chats
        .where('participantIds', arrayContains: myUid)
        .get(const GetOptions(source: Source.server));
    final Set<String> ids = <String>{};
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, dynamic> data = doc.data();
      final List<String> participants = _stringList(data['participantIds']);
      final String peerId = participants.firstWhere(
        (String id) => id != myUid,
        orElse: () => '',
      );
      final List<String> unreadBy = _stringList(data['unreadBy']);
      final List<String> seenBy = _stringList(data['seenBy']);
      final String lastSender = data['lastSenderId'] as String? ?? '';
      final bool unread = unreadBy.contains(myUid) ||
          (lastSender.isNotEmpty &&
              lastSender != myUid &&
              !seenBy.contains(myUid));
      if (unread && peerId.isNotEmpty) {
        ids.add(peerId);
      }
    }
    return ids;
  }

  /// True when either person has blocked the other.
  Future<bool> isMessagingClosed({
    required String myUid,
    required String peerId,
  }) async {
    if (myUid.isEmpty || peerId.isEmpty || myUid == peerId) {
      return true;
    }
    try {
      final List<UserModel?> people = await Future.wait(<Future<UserModel?>>[
        UserService.instance.fetch(myUid),
        UserService.instance.fetch(peerId),
      ]);
      final bool iBlocked =
          people[0]?.blockedUids.contains(peerId) ?? false;
      final bool theyBlocked =
          people[1]?.blockedUids.contains(myUid) ?? false;
      return iBlocked || theyBlocked;
    } catch (_) {
      // Rules still reject the write if a block exists.
      return false;
    }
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
    if (await isMessagingClosed(myUid: myUid, peerId: peerId)) {
      throw const MessageNotAllowed();
    }
    final String chatId = chatIdFor(myUid, peerId);
    final DocumentReference<Map<String, dynamic>> chatRef = _chats.doc(chatId);
    final Timestamp now = Timestamp.now();

    final Future<void> savedChat = chatRef.set(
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
    final Future<void> savedBell = NotificationService.instance
        .createMessage(
          recipientUid: peerId,
          actorId: myUid,
          actorUsername: myName,
          preview: clean,
        )
        .catchError((Object e) {
          debugPrint('createMessage failed: $e');
        });

    await savedChat;
    await chatRef.collection('messages').add(<String, dynamic>{
      'senderId': myUid,
      'text': clean,
      'createdAt': now,
    });
    await savedBell;
  }
}
