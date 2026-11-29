import 'package:cloud_firestore/cloud_firestore.dart';

/// In-app notification types.
enum NotificationType {
  follow,
  message,
  pendingRating,
}

extension NotificationTypeX on NotificationType {
  String get firestoreValue {
    switch (this) {
      case NotificationType.follow:
        return 'follow';
      case NotificationType.message:
        return 'message';
      case NotificationType.pendingRating:
        return 'pending_rating';
    }
  }

  static NotificationType fromFirestore(String? raw) {
    switch (raw) {
      case 'follow':
        return NotificationType.follow;
      case 'message':
        return NotificationType.message;
      case 'pending_rating':
        return NotificationType.pendingRating;
      default:
        return NotificationType.message;
    }
  }
}

/// One row in `users/{uid}/notifications/{id}`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorUsername,
    required this.title,
    required this.body,
    required this.read,
    required this.createdAt,
    this.recipeId,
    this.chatPeerId,
  });

  final String id;
  final NotificationType type;
  final String actorId;
  final String actorUsername;
  final String title;
  final String body;
  final bool read;
  final DateTime createdAt;
  final String? recipeId;
  final String? chatPeerId;

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Object? created = data['createdAt'];
    return AppNotification(
      id: doc.id,
      type: NotificationTypeX.fromFirestore(data['type'] as String?),
      actorId: data['actorId'] as String? ?? '',
      actorUsername: data['actorUsername'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      read: data['read'] as bool? ?? false,
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      recipeId: data['recipeId'] as String?,
      chatPeerId: data['chatPeerId'] as String?,
    );
  }
}
