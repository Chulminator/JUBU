import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/services/user_service.dart';
import '../../auth/views/title_badge_unlock_screen.dart';
import '../../messages/views/messages_screen.dart';
import '../../moderation/views/moderation_actions.dart';
import '../models/recipe_model.dart';
import '../services/recipe_service.dart';
import 'follow_list_screen.dart';
import 'recipe_detail_screen.dart';

/// Public cook page: profile summary + their recipes.
class CookProfileScreen extends StatefulWidget {
  const CookProfileScreen({
    super.key,
    required this.authorId,
    this.fallbackUsername = 'Cook',
  });

  final String authorId;
  final String fallbackUsername;

  @override
  State<CookProfileScreen> createState() => _CookProfileScreenState();
}

class _CookProfileScreenState extends State<CookProfileScreen> {
  bool _loading = true;
  UserModel? _profile;
  List<RecipeModel> _recipes = const <RecipeModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    UserModel? profile;
    List<RecipeModel> recipes = const <RecipeModel>[];
    try {
      profile = await UserService.instance.fetch(widget.authorId);
    } catch (_) {}
    try {
      recipes = await RecipeService.instance.getMyRecipes(widget.authorId);
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() {
      _profile = profile;
      _recipes = recipes;
      _loading = false;
    });
  }

  String get _displayName {
    final String? fromProfile = _profile?.username.trim();
    if (fromProfile != null && fromProfile.isNotEmpty) {
      return fromProfile;
    }
    if (_recipes.isNotEmpty && _recipes.first.username.trim().isNotEmpty) {
      return _recipes.first.username.trim();
    }
    return widget.fallbackUsername;
  }

  @override
  Widget build(BuildContext context) {
    final UserProvider me = context.watch<UserProvider>();
    final bool isMe = me.currentUser.uid == widget.authorId;
    final bool following = me.isFollowing(widget.authorId);
    final String? title = _profile?.equippedTitle ??
        (_recipes.isNotEmpty ? _recipes.first.authorTitle : null);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: Text('@$_displayName'),
        actions: <Widget>[
          if (!isMe)
            IconButton(
              tooltip: 'Report or block',
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                showModerationMenu(
                  context,
                  targetUid: widget.authorId,
                  handle: _displayName,
                  onBlocked: () {
                    if (mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                );
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: AppColors.surfaceMuted,
                        backgroundImage: (_profile?.photoUrl.trim().isNotEmpty ??
                                false)
                            ? NetworkImage(_profile!.photoUrl)
                            : null,
                        child: (_profile?.photoUrl.trim().isEmpty ?? true)
                            ? Text(
                                _displayName.isEmpty
                                    ? '?'
                                    : _displayName[0].toUpperCase(),
                                style: AppTextStyles.subtitle,
                              )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '@$_displayName',
                              style: AppTextStyles.subtitle,
                            ),
                            if (title != null && title.trim().isNotEmpty)
                              Text(
                                title,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            Text(
                              '${_recipes.length} cook log'
                              '${_recipes.length == 1 ? '' : 's'}',
                              style: AppTextStyles.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FollowCountsBar(
                    profileUid: widget.authorId,
                    followerUids: _profile?.followerUids ?? const <String>[],
                    followingUids: _profile?.followingUids ?? const <String>[],
                  ),
                  if (!isMe) ...<Widget>[
                    const SizedBox(height: 16),
                    if (me.isBlocked(widget.authorId))
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'You blocked this cook. Their posts stay out of '
                            'your feeds, and messages are off until you unblock.',
                            style: AppTextStyles.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () async {
                              final bool ok =
                                  await me.unblockUser(widget.authorId);
                              if (!context.mounted) {
                                return;
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Unblocked @$_displayName'
                                        : 'Could not unblock.',
                                  ),
                                ),
                              );
                              if (ok) {
                                setState(() {});
                              }
                            },
                            child: const Text('Unblock'),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final bool had = me.currentUser.titleBadges
                                    .contains('Fusion Alchemist');
                                final bool saved =
                                    await me.toggleFollow(widget.authorId);
                                if (!context.mounted) {
                                  return;
                                }
                                if (!saved) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content:
                                          Text('Could not update follow.'),
                                    ),
                                  );
                                  return;
                                }
                                await _load();
                                if (!context.mounted) {
                                  return;
                                }
                                if (!had &&
                                    me.currentUser.titleBadges
                                        .contains('Fusion Alchemist')) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const TitleBadgeUnlockScreen(
                                        badgeName: 'Fusion Alchemist',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child:
                                  Text(following ? 'Following' : 'Follow'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ChatThreadScreen(
                                      peerName: _displayName,
                                      peerId: widget.authorId,
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.onPrimary,
                              ),
                              child: const Text('Message'),
                            ),
                          ),
                        ],
                      ),
                  ],
                  const SizedBox(height: 24),
                  Text('Cook log', style: AppTextStyles.subtitle),
                  const SizedBox(height: 12),
                  if (_recipes.isEmpty)
                    Text(
                      'No public cook logs yet.',
                      style: AppTextStyles.bodySmall,
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _recipes.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 2,
                        crossAxisSpacing: 2,
                      ),
                      itemBuilder: (BuildContext context, int index) {
                        final RecipeModel r = _recipes[index];
                        return InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => RecipeDetailScreen(recipe: r),
                              ),
                            );
                          },
                          child: Image.network(
                            r.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (BuildContext context, Object error,
                                    StackTrace? stackTrace) =>
                                ColoredBox(
                              color: AppColors.surfaceMuted,
                              child: const Icon(Icons.restaurant),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }
}
