import 'package:cloud_firestore/cloud_firestore.dart';

/// A short public note under a recipe.
class RecipeComment {
  const RecipeComment({
    required this.id,
    required this.authorId,
    required this.username,
    required this.text,
    required this.createdAt,
    this.parentId,
  });

  final String id;
  final String authorId;
  final String username;
  final String text;
  final DateTime? createdAt;

  /// Set when this comment is a reply to a top-level comment. Replies cannot be nested further.
  final String? parentId;

  factory RecipeComment.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Object? rawTime = data['createdAt'];
    final String parent = (data['parentId'] as String? ?? '').trim();
    return RecipeComment(
      id: doc.id,
      authorId: data['authorId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: rawTime is Timestamp ? rawTime.toDate() : null,
      parentId: parent.isEmpty ? null : parent,
    );
  }
}
