import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/jubu_photo.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/services/user_service.dart';
import 'cook_profile_screen.dart';

/// Followers / Following lists with a top tab bar.
class FollowListScreen extends StatefulWidget {
  const FollowListScreen({
    super.key,
    required this.profileUid,
    required this.followerUids,
    required this.followingUids,
    this.initialTab = 0,
  });

  final String profileUid;
  final List<String> followerUids;
  final List<String> followingUids;

  /// 0 = Followers, 1 = Following.
  final int initialTab;

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<UserModel> _followers = const <UserModel>[];
  List<UserModel> _following = const <UserModel>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    UserModel? profile;
    try {
      profile = await UserService.instance.fetch(widget.profileUid);
    } catch (_) {}
    final List<String> followerIds =
        profile?.followerUids ?? widget.followerUids;
    final List<String> followingIds =
        profile?.followingUids ?? widget.followingUids;
    final List<UserModel> followers =
        await UserService.instance.fetchUsersByIds(followerIds);
    final List<UserModel> following =
        await UserService.instance.fetchUsersByIds(followingIds);
    if (!mounted) {
      return;
    }
    setState(() {
      _followers = followers;
      _following = following;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final UserProvider me = context.watch<UserProvider>();
    final bool mine = widget.profileUid == me.currentUser.uid;
    final List<UserModel> followers = mine
        ? _followers
            .where(
              (UserModel user) =>
                  me.currentUser.followerUids.contains(user.uid),
            )
            .toList()
        : _followers;
    final List<UserModel> following = mine
        ? _following
            .where((UserModel user) => me.isFollowing(user.uid))
            .toList()
        : _following;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Connections'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppColors.onPrimary,
          labelColor: AppColors.onPrimary,
          unselectedLabelColor: AppColors.onPrimary.withValues(alpha: 0.7),
          tabs: <Widget>[
            Tab(text: 'Followers ${followers.length}'),
            Tab(text: 'Following ${following.length}'),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : TabBarView(
              controller: _tabs,
              children: <Widget>[
                _UserList(
                  users: followers,
                  emptyLabel: 'No followers yet.',
                ),
                _UserList(
                  users: following,
                  emptyLabel: 'Not following anyone yet.',
                ),
              ],
            ),
    );
  }
}

class _UserList extends StatelessWidget {
  const _UserList({
    required this.users,
    required this.emptyLabel,
  });

  final List<UserModel> users;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return Center(
        child: Text(emptyLabel, style: AppTextStyles.bodySmall),
      );
    }
    final UserProvider me = context.watch<UserProvider>();
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: users.length,
      separatorBuilder: (BuildContext context, int index) =>
          const Divider(height: 1),
      itemBuilder: (BuildContext context, int index) {
        final UserModel user = users[index];
        final bool isMe = user.uid == me.currentUser.uid;
        final bool following = me.isFollowing(user.uid);
        final String handle =
            user.username.trim().isEmpty ? 'cook' : user.username.trim();
        final String? title = user.equippedTitle;

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.surfaceMuted,
            backgroundImage: jubuAvatarProvider(user.photoUrl),
            child: user.photoUrl.trim().isEmpty
                ? Text(
                    handle[0].toUpperCase(),
                    style: AppTextStyles.body,
                  )
                : null,
          ),
          title: Text('@$handle', style: AppTextStyles.body),
          subtitle: title != null && title.trim().isNotEmpty
              ? Text(
                  title,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.secondary,
                  ),
                )
              : null,
          trailing: isMe
              ? null
              : TextButton(
                  onPressed: () async {
                    final bool saved = await me.toggleFollow(user.uid);
                    if (!context.mounted) {
                      return;
                    }
                    if (!saved) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not update follow.'),
                        ),
                      );
                    }
                  },
                  child: Text(following ? 'Following' : 'Follow'),
                ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CookProfileScreen(
                  authorId: user.uid,
                  fallbackUsername: handle,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Two equal bars: Followers | Following. Opens [FollowListScreen].
class FollowCountsBar extends StatelessWidget {
  const FollowCountsBar({
    super.key,
    required this.profileUid,
    required this.followerUids,
    required this.followingUids,
  });

  final String profileUid;
  final List<String> followerUids;
  final List<String> followingUids;

  void _open(BuildContext context, int tab) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FollowListScreen(
          profileUid: profileUid,
          followerUids: followerUids,
          followingUids: followingUids,
          initialTab: tab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceMuted),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _CountTile(
              label: 'Followers',
              count: followerUids.length,
              onTap: () => _open(context, 0),
            ),
          ),
          Container(width: 1, height: 44, color: AppColors.surfaceMuted),
          Expanded(
            child: _CountTile(
              label: 'Following',
              count: followingUids.length,
              onTap: () => _open(context, 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: <Widget>[
            Text(
              '$count',
              style: AppTextStyles.subtitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 2),
            Text(label, style: AppTextStyles.bodySmall),
          ],
        ),
      ),
    );
  }
}
