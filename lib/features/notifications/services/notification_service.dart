import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';

/// Firestore `users/{uid}/notifications/{id}`.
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
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              _oneMessagePerPerson(
            snap.docs.map(AppNotification.fromFirestore).toList(),
          ),
        );
  }

  /// Newest message from each person stays. Older ones from that person drop.
  List<AppNotification> _oneMessagePerPerson(List<AppNotification> list) {
    final Set<String> seenActors = <String>{};
    final List<AppNotification> kept = <AppNotification>[];
    for (final AppNotification notification in list) {
      if (notification.type == NotificationType.message) {
        final String actor =
            notification.actorId.isEmpty ? notification.id : notification.actorId;
        if (!seenActors.add(actor)) {
          continue;
        }
      }
      kept.add(notification);
    }
    return kept;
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
    final QuerySnapshot<Map<String, dynamic>> snap = await _col(uid)
        .where('read', isEqualTo: false)
        .get();
    if (snap.docs.isEmpty) {
      return;
    }
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      batch.update(doc.reference, <String, dynamic>{'read': true});
    }
    await batch.commit();
  }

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
    await _col(recipientUid).add(<String, dynamic>{
      'type': NotificationType.follow.firestoreValue,
      'actorId': actorId,
      'actorUsername': handle,
      'title': 'New follower',
      'body': '@$handle started following you',
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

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
    final String clip =
        preview.length > 80 ? '${preview.substring(0, 80)}…' : preview;
    await _col(recipientUid).doc('message_$actorId').set(<String, dynamic>{
      'type': NotificationType.message.firestoreValue,
      'actorId': actorId,
      'actorUsername': handle,
      'title': 'New message',
      'body': '@$handle: $clip',
      'read': false,
      'chatPeerId': actorId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> createPendingRating({
    required String uid,
    required String recipeId,
    required String recipeTitle,
  }) async {
    if (uid.isEmpty || recipeId.isEmpty) {
      return;
    }
    await _col(uid).add(<String, dynamic>{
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
    });
  }
}
