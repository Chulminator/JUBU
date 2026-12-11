import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/jubu_photo.dart';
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

class _PrivateMark extends StatelessWidget {
  const _PrivateMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: const Color(0xCC000000),
      child: Text(
        'Private',
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.onPrimary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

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

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() => _loading = true);
    }
    UserModel? profile;
    List<RecipeModel> recipes = const <RecipeModel>[];
    final String me = context.read<UserProvider>().currentUser.uid;
    try {
      profile = await UserService.instance.fetch(widget.authorId);
    } catch (_) {}
    try {
      recipes = await RecipeService.instance.getMyRecipes(widget.authorId);
      if (widget.authorId != me) {
        recipes = recipes
            .where((RecipeModel recipe) => recipe.isPublic)
            .toList(growable: false);
      }
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() {
      _profile = profile;
      _recipes = recipes;
      _loading = false;
    });
    final UserProvider users = context.read<UserProvider>();
    if (profile == null ||
        widget.authorId.isEmpty ||
        widget.authorId == users.currentUser.uid) {
      return;
    }
    final int beforeFollowing = users.currentUser.followingUids.length;
    final int beforeFollowers = users.currentUser.followerUids.length;
    await users.alignFollowLink(widget.authorId);
    if (!mounted) {
      return;
    }
    final UserModel now = context.read<UserProvider>().currentUser;
    if (now.followingUids.length == beforeFollowing &&
        now.followerUids.length == beforeFollowers) {
      return;
    }
    final UserModel? fresh = await UserService.instance.fetch(widget.authorId);
    if (!mounted || fresh == null) {
      return;
    }
    setState(() => _profile = fresh);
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
                        backgroundImage: jubuAvatarProvider(
                          _profile?.photoUrl ?? '',
                        ),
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
                                await _load(showSpinner: false);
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
                                final bool wasFollowing =
                                    me.isFollowing(widget.authorId);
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
                                final UserModel? profile = _profile;
                                final String myUid = me.currentUser.uid;
                                if (profile != null && myUid.isNotEmpty) {
                                  final List<String> followers =
                                      List<String>.from(profile.followerUids);
                                  if (wasFollowing) {
                                    followers.remove(myUid);
                                  } else if (!followers.contains(myUid)) {
                                    followers.add(myUid);
                                  }
                                  setState(() {
                                    _profile = profile.copyWith(
                                      followerUids: followers,
                                    );
                                  });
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
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              JubuPhoto(url: r.imageUrl, fillerKey: r.id),
                              if (!r.isPublic)
                                const Positioned(
                                  left: 4,
                                  top: 4,
                                  child: _PrivateMark(),
                                ),
                            ],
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
