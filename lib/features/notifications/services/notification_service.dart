import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';

/// Firestore `users/{uid}/notifications/{id}`.
///
/// Message + follow events upsert fixed digests so the inbox shows one row
/// each ("Unread messages" / "New followers") instead of stacking forever.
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
          (QuerySnapshot<Map<String, dynamic>> snap) => snap.docs
              .map(AppNotification.fromFirestore)
              .toList(growable: false),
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

  /// One inbox row for all new followers until the user marks it read.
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
      type: NotificationType.follow,
      actorId: actorId,
      handle: handle,
      title: 'New followers',
      bodyFor: _followDigestBody,
    );
  }

  /// One inbox row for all unread chats until the user marks it read.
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
    await _upsertDigest(
      recipientUid: recipientUid,
      docId: NotificationServiceIds.digestMessages,
      type: NotificationType.message,
      actorId: actorId,
      handle: handle,
      title: 'Unread messages',
      bodyFor: _messageDigestBody,
    );
  }

  Future<void> _upsertDigest({
    required String recipientUid,
    required String docId,
    required NotificationType type,
    required String actorId,
    required String handle,
    required String title,
    required String Function(List<String> handles) bodyFor,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _col(recipientUid).doc(docId);

    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
      final Map<String, dynamic>? prev = snap.data();

      List<String> ids = <String>[];
      List<String> names = <String>[];
      final bool wasUnread = prev != null && prev['read'] != true;

      if (wasUnread) {
        ids = (prev['actorIds'] as List<dynamic>?)
                ?.map((dynamic e) => e.toString())
                .toList() ??
            <String>[];
        names = (prev['actorUsernames'] as List<dynamic>?)
                ?.map((dynamic e) => e.toString())
                .toList() ??
            <String>[];
      }

      final int existing = ids.indexOf(actorId);
      if (existing >= 0) {
        if (existing < names.length) {
          names[existing] = handle;
        }
      } else {
        ids.add(actorId);
        names.add(handle);
      }

      final Object? previousCreated = prev?['createdAt'];

      tx.set(ref, <String, dynamic>{
        'type': type.firestoreValue,
        'actorId': actorId,
        'actorUsername': handle,
        'actorIds': ids,
        'actorUsernames': names,
        'count': ids.length,
        'title': title,
        'body': bodyFor(names),
        'read': false,
        if (type == NotificationType.message && ids.length == 1)
          'chatPeerId': actorId,
        'createdAt': previousCreated ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static String _messageDigestBody(List<String> handles) {
    if (handles.isEmpty) {
      return 'You have unread messages';
    }
    if (handles.length == 1) {
      return '@${handles.first} sent you a message';
    }
    if (handles.length == 2) {
      return '@${handles[0]} and @${handles[1]} messaged you';
    }
    return '@${handles.first} and ${handles.length - 1} others messaged you';
  }

  static String _followDigestBody(List<String> handles) {
    if (handles.isEmpty) {
      return 'You have new followers';
    }
    if (handles.length == 1) {
      return '@${handles.first} started following you';
    }
    if (handles.length == 2) {
      return '@${handles[0]} and @${handles[1]} started following you';
    }
    return '@${handles.first} and ${handles.length - 1} others started following you';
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
