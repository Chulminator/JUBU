import 'package:cloud_firestore/cloud_firestore.dart';

/// In-app notification types.
enum NotificationType {
  follow,
  message,
  pendingRating,
  comment,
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
      case NotificationType.comment:
        return 'comment';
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
      case 'comment':
        return NotificationType.comment;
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
    this.actorIds = const <String>[],
    this.actorUsernames = const <String>[],
    this.count = 1,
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

  /// Digests: everyone who contributed since last read.
  final List<String> actorIds;
  final List<String> actorUsernames;
  final int count;

  bool get isDigest =>
      id == NotificationServiceIds.digestMessages ||
      id == NotificationServiceIds.digestFollows;

  /// Message alerts from cooks this user has blocked.
  bool isHiddenByBlock(Set<String> blockedUids) {
    if (blockedUids.isEmpty) {
      return false;
    }
    if (type == NotificationType.comment) {
      return blockedUids.contains(actorId);
    }
    if (type != NotificationType.message) {
      return false;
    }
    final List<String> ids =
        actorIds.isEmpty ? <String>[actorId] : actorIds;
    if (ids.isEmpty) {
      return false;
    }
    return ids.every(blockedUids.contains);
  }

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Object? created = data['updatedAt'] ?? data['createdAt'];
    return AppNotification(
      id: doc.id,
      type: NotificationTypeX.fromFirestore(data['type'] as String?),
      actorId: data['actorId'] as String? ?? '',
      actorUsername: data['actorUsername'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      read: data['read'] as bool? ?? false,
      createdAt: created is Timestamp
          ? created.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
      recipeId: data['recipeId'] as String?,
      chatPeerId: data['chatPeerId'] as String?,
      actorIds: (data['actorIds'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      actorUsernames: (data['actorUsernames'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      count: (data['count'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Fixed digest document ids.
class NotificationServiceIds {
  static const String digestMessages = 'digest_messages';
  static const String digestFollows = 'digest_follows';
}
