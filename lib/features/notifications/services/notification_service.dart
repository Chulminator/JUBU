import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';

/// Firestore `users/{uid}/notifications/{id}`.
///
/// Follows and messages are one row per person. A later event from that
/// person rewrites the same row so the bell text and time move.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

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
          (QuerySnapshot<Map<String, dynamic>> snap) => _collapseInbox(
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

  /// One bell row per follower. Rewritten in place so the same person does not stack.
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
    await _writeOwn(
      recipientUid: recipientUid,
      docId: 'follow_$actorId',
      data: <String, dynamic>{
        'type': NotificationType.follow.firestoreValue,
        'actorId': actorId,
        'actorUsername': handle,
        'actorIds': <String>[actorId],
        'actorUsernames': <String>[handle],
        'count': 1,
        'title': 'New follower',
        'body': '@$handle started following you',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  /// One bell row per sender. A later message from that person refreshes the same row.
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
    final String snippet = _snippet(preview);
    await _writeOwn(
      recipientUid: recipientUid,
      docId: 'message_$actorId',
      data: <String, dynamic>{
        'type': NotificationType.message.firestoreValue,
        'actorId': actorId,
        'actorUsername': handle,
        'actorIds': <String>[actorId],
        'actorUsernames': <String>[handle],
        'count': 1,
        'title': 'New message',
        'body': snippet.isEmpty
            ? '@$handle sent you a message'
            : '@$handle: $snippet',
        'read': false,
        'chatPeerId': actorId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  /// Writes the actor's own notification. No read: only the recipient can read these docs.
  Future<void> _writeOwn({
    required String recipientUid,
    required String docId,
    required Map<String, dynamic> data,
  }) {
    return _col(recipientUid).doc(docId).set(data, SetOptions(merge: true));
  }

  static String _snippet(String raw) {
    final String text = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length <= 80) {
      return text;
    }
    return '${text.substring(0, 77)}...';
  }

  /// One row per person for follows and messages. Pending ratings stay as they are.
  List<AppNotification> _collapseInbox(List<AppNotification> raw) {
    final Map<String, AppNotification> newest = <String, AppNotification>{};
    for (final AppNotification n in raw) {
      final bool group = n.type == NotificationType.message ||
          n.type == NotificationType.follow;
      final String actor = n.actorId.trim();
      final String key = group && actor.isNotEmpty
          ? '${n.type.firestoreValue}_$actor'
          : n.id;
      final AppNotification? prev = newest[key];
      if (prev == null || n.createdAt.isAfter(prev.createdAt)) {
        newest[key] = n;
      }
    }
    final List<AppNotification> list = newest.values.toList()
      ..sort(
        (AppNotification a, AppNotification b) =>
            b.createdAt.compareTo(a.createdAt),
      );
    return list;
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
}
