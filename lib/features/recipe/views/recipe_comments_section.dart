import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/user_provider.dart';
import '../../notifications/services/notification_service.dart';
import '../models/recipe_comment.dart';
import '../services/recipe_service.dart';
import 'cook_profile_screen.dart';

/// Public comments under one recipe. Oldest first, composer at the bottom.
class RecipeCommentsSection extends StatefulWidget {
  const RecipeCommentsSection({
    super.key,
    required this.recipeId,
    required this.recipeAuthorId,
    required this.recipeTitle,
  });

  final String recipeId;
  final String recipeAuthorId;
  final String recipeTitle;

  @override
  State<RecipeCommentsSection> createState() => _RecipeCommentsSectionState();
}

class _RecipeCommentsSectionState extends State<RecipeCommentsSection> {
  final TextEditingController _text = TextEditingController();
  bool _posting = false;
  String? _replyToId;
  String _replyToName = '';
  String _replyToAuthorId = '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (_posting) {
      return;
    }
    final String body = _text.text.trim();
    final user = context.read<UserProvider>().currentUser;
    if (body.isEmpty || user.uid.isEmpty || user.username.trim().isEmpty) {
      return;
    }
    final String? parentId = _replyToId;
    final String parentAuthorId = _replyToAuthorId;
    setState(() => _posting = true);
    try {
      await RecipeService.instance.addComment(
        recipeId: widget.recipeId,
        authorId: user.uid,
        username: user.username.trim(),
        text: body,
        parentId: parentId,
      );
      try {
        await NotificationService.instance.createComment(
          actorId: user.uid,
          actorUsername: user.username.trim(),
          recipeId: widget.recipeId,
          recipeTitle: widget.recipeTitle,
          recipeAuthorId: widget.recipeAuthorId,
          parentAuthorId: parentId == null ? null : parentAuthorId,
        );
      } catch (_) {}
      if (!mounted) {
        return;
      }
      _text.clear();
      _replyToId = null;
      _replyToName = '';
      _replyToAuthorId = '';
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not post comment: $e', maxLines: 3)),
      );
    } finally {
      if (mounted) {
        setState(() => _posting = false);
      }
    }
  }

  void _startReply(RecipeComment comment) {
    final String handle =
        comment.username.trim().isEmpty ? 'cook' : comment.username.trim();
    setState(() {
      _replyToId = comment.id;
      _replyToName = handle;
      _replyToAuthorId = comment.authorId;
    });
  }

  Future<void> _confirmDelete(
    RecipeComment comment, {
    List<String> replyIds = const <String>[],
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete comment?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Delete', style: TextStyle(color: AppColors.error)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await RecipeService.instance.deleteComment(
        widget.recipeId,
        comment.id,
        replyIds: replyIds,
      );
      if (mounted && _replyToId == comment.id) {
        setState(() {
          _replyToId = null;
          _replyToName = '';
          _replyToAuthorId = '';
        });
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete comment: $e', maxLines: 3)),
      );
    }
  }

  bool _canDelete(String uid, RecipeComment comment, RecipeComment? parent) {
    if (uid.isEmpty) {
      return false;
    }
    return uid == comment.authorId ||
        uid == widget.recipeAuthorId ||
        (parent != null && uid == parent.authorId);
  }

  String _when(DateTime? time) {
    if (time == null) {
      return 'Just now';
    }
    final Duration diff = DateTime.now().difference(time.toLocal());
    if (diff.inMinutes < 1) {
      return 'Just now';
    }
    if (diff.inHours < 1) {
      return '${diff.inMinutes}m';
    }
    if (diff.inDays < 1) {
      return '${diff.inHours}h';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays}d';
    }
    final DateTime local = time.toLocal();
    return '${local.month}/${local.day}';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final Set<String> blocked = user.blockedUids.toSet();
    final bool canPost = user.uid.isNotEmpty &&
        user.username.trim().isNotEmpty &&
        !blocked.contains(widget.recipeAuthorId);

    return StreamBuilder<List<RecipeComment>>(
      stream: RecipeService.instance.watchComments(widget.recipeId),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<RecipeComment>> snap,
      ) {
        final List<RecipeComment> all =
            snap.data ?? const <RecipeComment>[];
        final Set<String> blockedIds = all
            .where((RecipeComment c) => blocked.contains(c.authorId))
            .map((RecipeComment c) => c.id)
            .toSet();
        final Set<String> allIds = all.map((RecipeComment c) => c.id).toSet();
        final List<RecipeComment> visible = all
            .where((RecipeComment c) {
              if (blocked.contains(c.authorId)) {
                return false;
              }
              final String parent = c.parentId ?? '';
              return parent.isEmpty || !blockedIds.contains(parent);
            })
            .toList(growable: false);
        final Map<String, RecipeComment> byId = <String, RecipeComment>{
          for (final RecipeComment c in visible) c.id: c,
        };
        final List<RecipeComment> roots = visible
            .where((RecipeComment c) {
              final String parent = c.parentId ?? '';
              return parent.isEmpty || !allIds.contains(parent);
            })
            .toList(growable: false);
        final Map<String, List<RecipeComment>> replies =
            <String, List<RecipeComment>>{};
        for (final RecipeComment c in visible) {
          final String parent = c.parentId ?? '';
          if (parent.isEmpty || !byId.containsKey(parent)) {
            continue;
          }
          if ((byId[parent]!.parentId ?? '').isNotEmpty) {
            continue;
          }
          replies.putIfAbsent(parent, () => <RecipeComment>[]).add(c);
        }
        final String heading = visible.length == 1
            ? '1 comment'
            : '${visible.length} comments';
        final bool replying = _replyToId != null && _replyToName.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(heading, style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            if (snap.hasError)
              Text(
                'Could not load comments.',
                style: AppTextStyles.bodySmall,
              )
            else if (visible.isEmpty)
              Text('No comments yet.', style: AppTextStyles.bodySmall)
            else
              ...roots.map((RecipeComment comment) {
                final List<RecipeComment> thread =
                    replies[comment.id] ?? const <RecipeComment>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _CommentTile(
                      comment: comment,
                      canDelete: _canDelete(user.uid, comment, null),
                      canReply: canPost,
                      when: _when(comment.createdAt),
                      onDelete: () => _confirmDelete(
                        comment,
                        replyIds: thread
                            .map((RecipeComment c) => c.id)
                            .toList(growable: false),
                      ),
                      onReply: () => _startReply(comment),
                    ),
                    ...thread.map(
                      (RecipeComment reply) => Padding(
                        padding: const EdgeInsets.only(left: 28),
                        child: _CommentTile(
                          comment: reply,
                          canDelete: _canDelete(user.uid, reply, comment),
                          canReply: false,
                          when: _when(reply.createdAt),
                          onDelete: () => _confirmDelete(reply),
                          onReply: () {},
                        ),
                      ),
                    ),
                  ],
                );
              }),
            if (canPost) ...<Widget>[
              const SizedBox(height: 8),
              if (replying)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Reply to @$_replyToName',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _posting
                          ? null
                          : () => setState(() {
                                _replyToId = null;
                                _replyToName = '';
                                _replyToAuthorId = '';
                              }),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _text,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _post(),
                      decoration: InputDecoration(
                        hintText: replying ? 'Write a reply' : 'Add a comment',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _posting ? null : _post,
                    child: Text(_posting ? 'Posting' : 'Post'),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.canDelete,
    required this.canReply,
    required this.when,
    required this.onDelete,
    required this.onReply,
  });

  final RecipeComment comment;
  final bool canDelete;
  final bool canReply;
  final String when;
  final VoidCallback onDelete;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final String handle =
        comment.username.trim().isEmpty ? 'cook' : comment.username.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    GestureDetector(
                      onTap: comment.authorId.trim().isEmpty
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CookProfileScreen(
                                    authorId: comment.authorId,
                                    fallbackUsername: handle,
                                  ),
                                ),
                              );
                            },
                      child: Text(
                        '@$handle',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(when, style: AppTextStyles.bodySmall),
                  ],
                ),
                const SizedBox(height: 2),
                Text(comment.text, style: AppTextStyles.body),
                if (canReply)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: onReply,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Reply'),
                    ),
                  ),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: 'Delete comment',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20),
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
