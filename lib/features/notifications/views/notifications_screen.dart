import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/user_provider.dart';
import '../../messages/views/messages_screen.dart';
import '../../recipe/views/cook_profile_screen.dart';
import '../../recipe/views/follow_list_screen.dart';
import '../../recipe/views/pending_ratings_screen.dart';
import '../../recipe/views/rate_recipe_screen.dart';
import '../../recipe/views/recipe_detail_screen.dart';
import '../../recipe/services/recipe_service.dart';
import '../models/app_notification.dart';
import '../services/notification_service.dart';

/// In-app notification inbox (follow, message, pending rating).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  Future<void> _open(
    BuildContext context,
    AppNotification n,
    String myUid,
  ) async {
    try {
      await NotificationService.instance.markRead(myUid, n.id);
    } catch (_) {}
    if (!context.mounted) {
      return;
    }
    switch (n.type) {
      case NotificationType.follow:
        if (n.isDigest || n.count > 1 || n.actorIds.length > 1) {
          final user = context.read<UserProvider>().currentUser;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FollowListScreen(
                profileUid: myUid,
                followerUids: user.followerUids,
                followingUids: user.followingUids,
                initialTab: 0,
              ),
            ),
          );
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CookProfileScreen(
              authorId: n.actorId,
              fallbackUsername: n.actorUsername,
            ),
          ),
        );
        return;
      case NotificationType.message:
        if (n.isDigest) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                backgroundColor: AppColors.background,
                appBar: AppBar(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  title: const Text('Messages'),
                ),
                body: const MessagesScreen(),
              ),
            ),
          );
          return;
        }
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChatThreadScreen(
              peerId: n.chatPeerId ?? n.actorId,
              peerName: n.actorUsername.trim().isEmpty
                  ? 'Cook'
                  : n.actorUsername,
            ),
          ),
        );
        return;
      case NotificationType.comment:
        final String? commentedId = n.recipeId;
        if (commentedId == null || commentedId.isEmpty) {
          return;
        }
        try {
          final recipe = await RecipeService.instance.getRecipe(commentedId);
          if (!context.mounted || recipe == null) {
            return;
          }
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(recipe: recipe),
            ),
          );
        } catch (_) {}
        return;
      case NotificationType.pendingRating:
        final String? recipeId = n.recipeId;
        if (recipeId == null || recipeId.isEmpty) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PendingRatingsScreen(),
            ),
          );
          return;
        }
        try {
          final recipe = await RecipeService.instance.getRecipe(recipeId);
          if (!context.mounted) {
            return;
          }
          if (recipe != null) {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RateRecipeScreen(recipe: recipe),
              ),
            );
          } else {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PendingRatingsScreen(),
              ),
            );
          }
        } catch (_) {
          if (!context.mounted) {
            return;
          }
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PendingRatingsScreen(),
            ),
          );
        }
        return;
    }
  }

  IconData _iconFor(NotificationType type) {
    switch (type) {
      case NotificationType.follow:
        return Icons.person_add_alt_1_outlined;
      case NotificationType.message:
        return Icons.chat_bubble_outline;
      case NotificationType.pendingRating:
        return Icons.star_outline;
      case NotificationType.comment:
        return Icons.mode_comment_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          title: const Text('Notifications'),
        ),
        body: Center(
          child: Text(
            'Sign in to see notifications.',
            style: AppTextStyles.bodySmall,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Notifications'),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              try {
                await NotificationService.instance.markAllRead(uid);
              } catch (_) {}
            },
            child: const Text(
              'Mark all read',
              style: TextStyle(color: AppColors.onPrimary),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: NotificationService.instance.watchNotifications(uid),
        builder: (
          BuildContext context,
          AsyncSnapshot<List<AppNotification>> snapshot,
        ) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load notifications.\n'
                  'Publish the users/notifications Firestore rule, then retry.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }
          final Set<String> blocked = context
              .watch<UserProvider>()
              .currentUser
              .blockedUids
              .toSet();
          final List<AppNotification> list = snapshot.data!
              .where(
                (AppNotification n) => !n.isHiddenByBlock(blocked),
              )
              .toList(growable: false);
          if (list.isEmpty) {
            return Center(
              child: Text(
                'No notifications yet.\n'
                'Follows, messages, comments, and cook ratings show up here.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall,
              ),
            );
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (BuildContext context, int index) =>
                const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              final AppNotification n = list[index];
              return ListTile(
                tileColor: n.read ? null : AppColors.secondaryLight,
                leading: Icon(
                  _iconFor(n.type),
                  color: AppColors.primary,
                ),
                title: Text(
                  n.title,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
                  ),
                ),
                subtitle: Text(n.body, style: AppTextStyles.bodySmall),
                trailing: Text(
                  _formatTime(n.createdAt),
                  style: AppTextStyles.bodySmall,
                ),
                onTap: () => _open(context, n, uid),
              );
            },
          );
        },
      ),
    );
  }

  String _formatTime(DateTime t) {
    final Duration d = DateTime.now().difference(t);
    if (d.inMinutes < 1) {
      return 'now';
    }
    if (d.inHours < 1) {
      return '${d.inMinutes}m';
    }
    if (d.inDays < 1) {
      return '${d.inHours}h';
    }
    if (d.inDays < 7) {
      return '${d.inDays}d';
    }
    return '${t.month}/${t.day}';
  }
}
