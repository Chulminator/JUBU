import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';

/// Firestore `users/{uid}/notifications/{id}`.
///
/// Messages share one row (`digest_messages`) and follows share one row
/// (`digest_follows`). Each row keeps updating until it is marked read.
/// Pending ratings stay one row per recipe.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const int _maxNames = 20;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  Stream<List<AppNotification>> watchNotifications(String uid) {
    if (uid.isEmpty) {
      return Stream<List<AppNotification>>.value(const <AppNotification>[]);
    }
    return _col(uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) => _presentInbox(
            snap.docs.map(AppNotification.fromFirestore).toList(),
          ),
        );
  }

  Stream<int> watchUnreadCount(String uid) {
    return watchNotifications(uid).map(
      (List<AppNotification> list) =>
          list.where((AppNotification n) => !n.read).length,
    );
  }

  Future<void> markRead(String uid, String notificationId) async {
    if (notificationId == NotificationServiceIds.digestMessages) {
      await _markTypeRead(uid, NotificationType.message.firestoreValue);
      return;
    }
    if (notificationId == NotificationServiceIds.digestFollows) {
      await _markTypeRead(uid, NotificationType.follow.firestoreValue);
      return;
    }
    await _col(uid).doc(notificationId).update(<String, dynamic>{
      'read': true,
    });
  }

  Future<void> markAllRead(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _col(uid).where('read', isEqualTo: false).get();
    if (snap.docs.isEmpty) {
      return;
    }
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      batch.update(doc.reference, <String, dynamic>{'read': true});
    }
    await batch.commit();
  }

  Future<void> _markTypeRead(String uid, String type) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _col(uid).where('type', isEqualTo: type).get();
    if (snap.docs.isEmpty) {
      return;
    }
    final WriteBatch batch = _db.batch();
    var updates = 0;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      if (doc.data()['read'] == true) {
        continue;
      }
      batch.update(doc.reference, <String, dynamic>{'read': true});
      updates++;
    }
    if (updates == 0) {
      return;
    }
    await batch.commit();
  }

  /// Adds this cook to the single follow line. A read line starts over.
  Future<void> createFollow({
    required String recipientUid,
    required String actorId,
    required String actorUsername,
  }) async {
    if (recipientUid.isEmpty || actorId.isEmpty || recipientUid == actorId) {
      return;
    }
    final String handle =
        actorUsername.trim().isEmpty ? 'someone' : actorUsername.trim();
    await _upsertDigest(
      recipientUid: recipientUid,
      docId: NotificationServiceIds.digestFollows,
      type: NotificationType.follow.firestoreValue,
      actorId: actorId,
      handle: handle,
      titleFor: _followTitle,
      bodyFor: _followBody,
    );
  }

  /// Drops message alerts for chats that are already read.
  /// People who still have an unread chat stay on the one line.
  Future<void> syncMessageAlerts({
    required String uid,
    required Set<String> unreadPeerIds,
  }) async {
    if (uid.isEmpty) {
      return;
    }
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _col(uid).where('type', isEqualTo: 'message').get();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      if (doc.id == NotificationServiceIds.digestMessages) {
        await _shrinkMessageDigest(doc.reference, doc.data(), unreadPeerIds);
        continue;
      }
      final String actor = doc.data()['actorId'] as String? ?? '';
      if (doc.data()['read'] == true || unreadPeerIds.contains(actor)) {
        continue;
      }
      try {
        await doc.reference.update(<String, dynamic>{'read': true});
      } catch (_) {}
    }
  }

  Future<void> _shrinkMessageDigest(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
    Set<String> unreadPeerIds,
  ) async {
    final List<String> ids = _stringList(data['actorIds']);
    final List<String> names = _stringList(data['actorUsernames']);
    if (ids.isEmpty) {
      final String only = data['actorId'] as String? ?? '';
      if (only.isNotEmpty) {
        ids.add(only);
        names.add(data['actorUsername'] as String? ?? 'someone');
      }
    }
    final List<String> keptIds = <String>[];
    final List<String> keptNames = <String>[];
    for (int i = 0; i < ids.length; i++) {
      if (!unreadPeerIds.contains(ids[i]) || keptIds.contains(ids[i])) {
        continue;
      }
      keptIds.add(ids[i]);
      keptNames.add(
        i < names.length && names[i].trim().isNotEmpty ? names[i] : 'someone',
      );
    }
    if (keptIds.isEmpty) {
      if (data['read'] == true) {
        return;
      }
      try {
        await ref.update(<String, dynamic>{'read': true});
      } catch (_) {}
      return;
    }
    try {
      await ref.update(<String, dynamic>{
        'actorId': keptIds.first,
        'actorUsername': keptNames.first,
        'actorIds': keptIds,
        'actorUsernames': keptNames,
        'count': keptIds.length,
        'chatPeerId': keptIds.first,
        'title': 'Unread messages',
        'body': _messageBody(keptNames),
        'read': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Older rules only allow the owner to change `read`.
    }
  }

  /// Adds this cook to the single message line. A read line starts over.
  Future<void> createMessage({
    required String recipientUid,
    required String actorId,
    required String actorUsername,
    required String preview,
  }) async {
    if (recipientUid.isEmpty || actorId.isEmpty || recipientUid == actorId) {
      return;
    }
    final String handle =
        actorUsername.trim().isEmpty ? 'someone' : actorUsername.trim();
    // The shared line names people. [preview] stays on the chat itself.
    await _upsertDigest(
      recipientUid: recipientUid,
      docId: NotificationServiceIds.digestMessages,
      type: NotificationType.message.firestoreValue,
      actorId: actorId,
      handle: handle,
      titleFor: (_) => 'Unread messages',
      bodyFor: _messageBody,
      extra: <String, dynamic>{
        'chatPeerId': actorId,
        'preview': preview.trim(),
      },
    );
  }

  Future<void> _upsertDigest({
    required String recipientUid,
    required String docId,
    required String type,
    required String actorId,
    required String handle,
    required String Function(int count) titleFor,
    required String Function(List<String> names) bodyFor,
    Map<String, dynamic> extra = const <String, dynamic>{},
  }) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _col(recipientUid).doc(docId);
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
      final Map<String, dynamic>? data = snap.data();
      final bool fresh = !snap.exists || data?['read'] == true;
      final List<String> ids = fresh ? <String>[] : _stringList(data?['actorIds']);
      final List<String> names =
          fresh ? <String>[] : _stringList(data?['actorUsernames']);
      final int existing = ids.indexOf(actorId);
      if (existing >= 0) {
        ids.removeAt(existing);
        if (existing < names.length) {
          names.removeAt(existing);
        }
      }
      ids.insert(0, actorId);
      names.insert(0, handle);
      if (ids.length > _maxNames) {
        ids.removeRange(_maxNames, ids.length);
      }
      if (names.length > ids.length) {
        names.removeRange(ids.length, names.length);
      }
      while (names.length < ids.length) {
        names.add('someone');
      }
      final Map<String, dynamic> next = <String, dynamic>{
        'type': type,
        'actorId': actorId,
        'actorUsername': handle,
        'actorIds': ids,
        'actorUsernames': names,
        'count': ids.length,
        'title': titleFor(ids.length),
        'body': bodyFor(names),
        'read': false,
        'updatedAt': FieldValue.serverTimestamp(),
        ...extra,
      };
      if (fresh) {
        next['createdAt'] = FieldValue.serverTimestamp();
      }
      tx.set(ref, next, SetOptions(merge: true));
    });
  }

  /// Tells the recipe author, and the parent comment's author on a reply.
  /// One row per recipe. A newer comment replaces that row.
  Future<void> createComment({
    required String actorId,
    required String actorUsername,
    required String recipeId,
    required String recipeTitle,
    required String recipeAuthorId,
    String? parentAuthorId,
  }) async {
    if (actorId.isEmpty || recipeId.isEmpty) {
      return;
    }
    final String handle =
        actorUsername.trim().isEmpty ? 'someone' : actorUsername.trim();
    final String titleName =
        recipeTitle.trim().isEmpty ? 'your recipe' : recipeTitle.trim();
    final String parent = parentAuthorId?.trim() ?? '';
    final Set<String> recipients = <String>{};
    if (recipeAuthorId.isNotEmpty && recipeAuthorId != actorId) {
      recipients.add(recipeAuthorId);
    }
    if (parent.isNotEmpty && parent != actorId) {
      recipients.add(parent);
    }
    for (final String uid in recipients) {
      final bool replyToThem = parent == uid;
      await _col(uid).doc('comment_$recipeId').set(<String, dynamic>{
        'type': NotificationType.comment.firestoreValue,
        'actorId': actorId,
        'actorUsername': handle,
        'title': replyToThem ? 'New reply' : 'New comment',
        'body': replyToThem
            ? '@$handle replied to your comment'
            : '@$handle commented on “$titleName”',
        'read': false,
        'recipeId': recipeId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> createPendingRating({
    required String uid,
    required String recipeId,
    required String recipeTitle,
  }) async {
    if (uid.isEmpty || recipeId.isEmpty) {
      return;
    }
    await _col(uid).doc('pending_$recipeId').set(<String, dynamic>{
      'type': NotificationType.pendingRating.firestoreValue,
      'actorId': uid,
      'actorUsername': '',
      'title': 'Rate your cook',
      'body': recipeTitle.trim().isEmpty
          ? 'You have a recipe waiting for a rating'
          : 'Rate “${recipeTitle.trim()}”',
      'read': false,
      'recipeId': recipeId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// One message line, one follow line. Older per-person rows fold into those.
  List<AppNotification> _presentInbox(List<AppNotification> raw) {
    final List<AppNotification> messages = <AppNotification>[];
    final List<AppNotification> follows = <AppNotification>[];
    final List<AppNotification> rest = <AppNotification>[];
    for (final AppNotification n in raw) {
      switch (n.type) {
        case NotificationType.message:
          messages.add(n);
        case NotificationType.follow:
          follows.add(n);
        case NotificationType.pendingRating:
        case NotificationType.comment:
          rest.add(n);
      }
    }
    final List<AppNotification> shown = <AppNotification>[...rest];
    final AppNotification? messageLine = _oneLine(
      messages,
      digestId: NotificationServiceIds.digestMessages,
      titleFor: (_) => 'Unread messages',
      bodyFor: _messageBody,
    );
    final AppNotification? followLine = _oneLine(
      follows,
      digestId: NotificationServiceIds.digestFollows,
      titleFor: _followTitle,
      bodyFor: _followBody,
    );
    if (messageLine != null && !messageLine.read) {
      shown.add(messageLine);
    }
    if (followLine != null) {
      shown.add(followLine);
    }
    shown.sort(
      (AppNotification a, AppNotification b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return shown;
  }

  AppNotification? _oneLine(
    List<AppNotification> rows, {
    required String digestId,
    required String Function(int count) titleFor,
    required String Function(List<String> names) bodyFor,
  }) {
    if (rows.isEmpty) {
      return null;
    }
    for (final AppNotification row in rows) {
      if (row.id == digestId) {
        return row;
      }
    }
    final List<AppNotification> unread =
        rows.where((AppNotification n) => !n.read).toList();
    final List<AppNotification> source = unread.isEmpty ? rows : unread;
    source.sort(
      (AppNotification a, AppNotification b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    final List<String> ids = <String>[];
    final List<String> names = <String>[];
    for (final AppNotification row in source) {
      final String id = row.actorId.trim();
      if (id.isEmpty || ids.contains(id)) {
        continue;
      }
      ids.add(id);
      final String name = row.actorUsername.trim().isEmpty
          ? 'someone'
          : row.actorUsername.trim();
      names.add(name);
      if (ids.length >= _maxNames) {
        break;
      }
    }
    if (ids.isEmpty) {
      return source.first;
    }
    return AppNotification(
      id: digestId,
      type: source.first.type,
      actorId: ids.first,
      actorUsername: names.first,
      title: titleFor(ids.length),
      body: bodyFor(names),
      read: unread.isEmpty,
      createdAt: source.first.createdAt,
      actorIds: ids,
      actorUsernames: names,
      count: ids.length,
      chatPeerId: source.first.chatPeerId,
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) {
      return <String>[];
    }
    return raw.map((dynamic e) => e.toString()).where((String s) => s.isNotEmpty).toList();
  }

  static String _followTitle(int count) =>
      count <= 1 ? 'New follower' : 'New followers';

  static String _followBody(List<String> names) {
    if (names.isEmpty) {
      return 'Someone started following you';
    }
    final String first = names.first;
    final int others = names.length - 1;
    if (others <= 0) {
      return '@$first started following you';
    }
    if (others == 1) {
      return '@$first and 1 other started following you';
    }
    return '@$first and $others others started following you';
  }

  static String _messageBody(List<String> names) {
    if (names.isEmpty) {
      return 'You have a new message';
    }
    final String first = names.first;
    final int others = names.length - 1;
    if (others <= 0) {
      return '@$first messaged you';
    }
    if (others == 1) {
      return '@$first and 1 other messaged you';
    }
    return '@$first and $others others messaged you';
  }
}
