import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/jubu_logo.dart';
import '../../../core/widgets/jubu_photo.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/services/user_service.dart';
import '../../auth/views/legal_screen.dart';
import '../../auth/views/onboarding_screen.dart';
import '../../auth/views/title_badge_screen.dart';
import '../../debug/views/debug_hub_screen.dart';
import '../../moderation/views/blocked_users_screen.dart';
import '../../messages/services/message_service.dart';
import '../../messages/views/messages_screen.dart';
import '../../notifications/models/app_notification.dart';
import '../../notifications/services/notification_service.dart';
import '../../notifications/views/notifications_screen.dart';
import '../models/dietary_flags.dart';
import '../models/recipe_model.dart';
import '../services/mock_recipe_service.dart';
import '../services/recipe_recommend.dart';
import '../services/recipe_service.dart';
import '../services/storage_service.dart';
import 'create_recipe_screen.dart';
import 'cook_profile_screen.dart';
import 'dietary_guide_screen.dart';
import 'follow_list_screen.dart';
import 'pending_ratings_screen.dart';
import 'recipe_detail_screen.dart';

/// Bottom-nav home: Friends / Explore / Messages / My Log + FAB.
class RecipeFeedScreen extends StatefulWidget {
  const RecipeFeedScreen({super.key});

  @override
  State<RecipeFeedScreen> createState() => _RecipeFeedScreenState();
}

class _RecipeFeedScreenState extends State<RecipeFeedScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  StreamSubscription<List<RecipeModel>>? _recipesSub;
  List<RecipeModel> _recipes = const <RecipeModel>[];
  List<RecipeModel> _myRecipes = const <RecipeModel>[];
  bool _useMock = false;
  bool _seedAttempted = false;
  bool _seedCleanupAttempted = false;
  List<ChatThreadSummary> _inbox = const <ChatThreadSummary>[];
  String? _unreadListenUid;
  StreamSubscription<List<ChatThreadSummary>>? _unreadSub;
  int _homeMixNonce = 0;
  String _homeMixKey = '';
  List<RecipeModel> _homeMixCache = const <RecipeModel>[];

  @override
  void initState() {
    super.initState();
    _recipesSub = RecipeService.instance.getRecipesStream().listen(
      (List<RecipeModel> list) async {
        if (!_seedAttempted) {
          _seedAttempted = true;
          try {
            final int written =
                await RecipeService.instance.seedInitialDataIfEmpty();
            debugPrint('JUBU seed upsert wrote $written docs');
            await RecipeService.instance.patchSeedMetadata();
          } catch (e, st) {
            debugPrint('JUBU seed failed: $e\n$st');
            if (list.isEmpty && mounted) {
              setState(() => _useMock = true);
            }
          }
        }
        if (!_seedCleanupAttempted) {
          _seedCleanupAttempted = true;
          try {
            await RecipeService.instance.cleanupDuplicateSeedPosts();
          } catch (e) {
            debugPrint('JUBU seed cleanup failed: $e');
          }
        }
        if (!mounted) {
          return;
        }
        if (list.isEmpty && _useMock) {
          return;
        }
        setState(() {
          _useMock = false;
          // Merge local catalog so Explore shows ~30 even before stream catches up.
          _recipes = RecipeService.instance.mergeWithLocalSeeds(list);
        });
        await _loadMyRecipes();
      },
      onError: (Object e) {
        debugPrint('JUBU recipes stream error: $e');
        if (mounted) {
          setState(() {
            _useMock = true;
            _recipes = RecipeService.instance.mergeWithLocalSeeds(
              MockRecipeService.getRecipes(),
            );
          });
        }
      },
    );
  }

  Future<void> _loadMyRecipes() async {
    if (_useMock) {
      return;
    }
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) {
        setState(() => _myRecipes = const <RecipeModel>[]);
      }
      return;
    }
    try {
      final List<RecipeModel> mine =
          await RecipeService.instance.getMyRecipes(uid);
      if (mounted) {
        setState(() => _myRecipes = mine);
      }
    } catch (_) {
      // Keep the last My Log list. Feed itself falls back only on stream error.
    }
  }

  void _listenForUnreadChats(String uid) {
    if (_unreadListenUid == uid) {
      return;
    }
    _unreadListenUid = uid;
    _unreadSub?.cancel();
    if (uid.isEmpty) {
      _inbox = const <ChatThreadSummary>[];
      return;
    }
    _unreadSub = MessageService.instance.watchInbox(uid).listen(
      (List<ChatThreadSummary> list) {
        if (!mounted) {
          return;
        }
        setState(() => _inbox = list);
      },
    );
  }

  @override
  void dispose() {
    _recipesSub?.cancel();
    _unreadSub?.cancel();
    super.dispose();
  }

  Future<void> _openCreateRecipe() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CreateRecipeScreen(),
      ),
    );
    if (mounted) {
      await _loadMyRecipes();
    }
  }

  /// Stable until pull-to-refresh bumps [_homeMixNonce] or inputs change.
  List<RecipeModel> _friendsHomeMix({
    required List<RecipeModel> pool,
    required List<String> followingUids,
    required List<String> preferredCuisines,
    required Set<String> blockedUids,
  }) {
    final String key = <String>[
      '$_homeMixNonce',
      followingUids.join(','),
      preferredCuisines.join(','),
      blockedUids.join(','),
      pool.map((RecipeModel r) => r.id).join(','),
    ].join('|');
    if (key == _homeMixKey) {
      return _homeMixCache;
    }
    _homeMixKey = key;
    _homeMixCache = buildFriendsHomeFeed(
      recipes: pool,
      followingUids: followingUids,
      preferredCuisines: preferredCuisines,
      blockedUids: blockedUids,
    );
    return _homeMixCache;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final String myUid = user.uid;
    final List<RecipeModel> recipes =
        _useMock ? MockRecipeService.getRecipes() : _recipes;
    // Explore = discovery of others (search included via same list).
    final Set<String> blocked = user.blockedUids.toSet();
    final List<RecipeModel> exploreRecipes = recipes
        .where(
          (RecipeModel r) =>
              r.isPublic &&
              (myUid.isEmpty || r.authorId != myUid) &&
              !blocked.contains(r.authorId),
        )
        .toList(growable: false);
    final List<RecipeModel> sampleRecipes = MockRecipeService.getRecipes()
        .where(
          (RecipeModel r) =>
              r.isPublic &&
              r.authorId != MockRecipeService.currentUserId &&
              !blocked.contains(r.authorId),
        )
        .toList(growable: false);
    final bool showSampleExplore = exploreRecipes.isEmpty;
    final List<RecipeModel> homePool =
        showSampleExplore ? sampleRecipes : exploreRecipes;
    final List<RecipeModel> homeRecipes = _friendsHomeMix(
      pool: homePool,
      followingUids: user.followingUids,
      preferredCuisines: user.preferredCuisines,
      blockedUids: blocked,
    );
    final List<RecipeModel> myRecipes =
        _useMock ? MockRecipeService.getMyRecipes() : _myRecipes;
    final photoUrl =
        context.watch<UserProvider>().currentUser.photoUrl.trim();
    _listenForUnreadChats(myUid);
    final int unreadChats = _inbox
        .where(
          (ChatThreadSummary thread) =>
              thread.unread && !blocked.contains(thread.peerId),
        )
        .length;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppColors.background,
        endDrawer: _SettingsEndDrawer(onChanged: () => setState(() {})),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          centerTitle: true,
          // Balance the two action icons so "JUBU" sits visually centered.
          leadingWidth: 96,
          leading: const SizedBox.shrink(),
          toolbarHeight: 72,
          title: const JubuLogo.still(height: 52),
          actions: <Widget>[
            StreamBuilder<List<AppNotification>>(
              stream: myUid.isEmpty
                  ? Stream<List<AppNotification>>.value(
                      const <AppNotification>[],
                    )
                  : NotificationService.instance.watchNotifications(myUid),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<AppNotification>> snap,
              ) {
                final int unread = (snap.data ?? const <AppNotification>[])
                    .where(
                      (AppNotification n) =>
                          !n.read && !n.isHiddenByBlock(blocked),
                    )
                    .length;
                return IconButton(
                  tooltip: 'Notifications',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(fontSize: 10),
                    ),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings',
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
          ],
        ),
        body: Stack(
          children: <Widget>[
            TabBarView(
              children: <Widget>[
                _FriendsFeedView(
                  recipes: homeRecipes,
                  showingSamples: showSampleExplore && homeRecipes.isNotEmpty,
                  onRefresh: () async {
                    if (!mounted) {
                      return;
                    }
                    setState(() => _homeMixNonce++);
                  },
                ),
                _RecipeOnlyMetaGrid(
                  recipes: showSampleExplore ? sampleRecipes : exploreRecipes,
                  showingSamples: showSampleExplore,
                ),
                const MessagesScreen(),
                _MyLogView(recipes: myRecipes),
              ],
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: FloatingActionButton.small(
                heroTag: 'debug_hub_fab',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DebugHubScreen(),
                    ),
                  );
                },
                backgroundColor: AppColors.secondary,
                foregroundColor: AppColors.onPrimary,
                tooltip: 'Debug screens',
                child: const Icon(Icons.bug_report_outlined),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Material(
          color: AppColors.cardBackground,
          elevation: 8,
          child: SafeArea(
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                TabBar(
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  tabs: <Widget>[
                    const Tab(icon: Icon(Icons.home_outlined)),
                    const Tab(icon: Icon(Icons.search)),
                    Tab(
                      icon: Badge(
                        isLabelVisible: unreadChats > 0,
                        label: Text(
                          unreadChats > 9 ? '9+' : '$unreadChats',
                          style: const TextStyle(fontSize: 10),
                        ),
                        child: const Icon(Icons.chat_bubble_outline),
                      ),
                    ),
                    Tab(icon: _ProfileTabIcon(photoUrl: photoUrl)),
                  ],
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'create_recipe_fab',
          onPressed: _openCreateRecipe,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          tooltip: 'New recipe',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

/// Settings panel that slides in from the right.
class _SettingsEndDrawer extends StatelessWidget {
  const _SettingsEndDrawer({required this.onChanged});

  final VoidCallback onChanged;

  Future<void> _pickProfilePhoto(BuildContext context) async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (file == null || !context.mounted) {
      return;
    }
    final String uid = context.read<UserProvider>().currentUser.uid;
    String url = file.path;
    try {
      url = await StorageService.instance.uploadUserFile(
        uid: uid,
        localPath: file.path,
        folder: 'avatar',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Photo upload failed: $e', maxLines: 6),
            duration: const Duration(seconds: 8),
          ),
        );
      }
      return;
    }
    if (!context.mounted) {
      return;
    }
    final bool saved =
        await context.read<UserProvider>().updatePreferences(photoUrl: url);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save your profile.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final int pendingCount = user.pendingRatingIds.length;

    return Drawer(
      backgroundColor: AppColors.cardBackground,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text('Settings', style: AppTextStyles.subtitle),
            ),
            const Divider(height: 1),
            ListTile(
              leading: _ProfileAvatar(photoUrl: user.photoUrl, radius: 22),
              title: const Text('Profile photo'),
              subtitle: Text(
                user.photoUrl.trim().isEmpty
                    ? 'Add a photo from your gallery'
                    : 'Tap to change',
                style: AppTextStyles.bodySmall,
              ),
              onTap: () => _pickProfilePhoto(context),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: const Text('Push notifications'),
              subtitle: Text(
                'Lock-screen alerts for new messages and followers',
                style: AppTextStyles.bodySmall,
              ),
              value: user.pushAlertsEnabled,
              activeThumbColor: AppColors.primary,
              onChanged: (bool value) async {
                final bool saved = await context
                    .read<UserProvider>()
                    .updatePreferences(
                      pushMessages: value,
                      pushFollows: value,
                    );
                if (!saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save notification setting.'),
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Profile & units'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const OnboardingScreen(fromSettings: true),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('Awaiting your rating'),
              subtitle: Text(
                pendingCount == 0
                    ? 'No cooks waiting'
                    : '$pendingCount waiting to rate',
                style: AppTextStyles.bodySmall,
              ),
              trailing: pendingCount > 0
                  ? CircleAvatar(
                      radius: 12,
                      backgroundColor: AppColors.swapHighlight,
                      child: Text(
                        '$pendingCount',
                        style: const TextStyle(
                          color: AppColors.onPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: () async {
                Navigator.of(context).pop();
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PendingRatingsScreen(),
                  ),
                );
                onChanged();
              },
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events_outlined),
              title: const Text('Title badge'),
              subtitle: Text(
                user.equippedTitle?.trim().isNotEmpty == true
                    ? user.equippedTitle!
                    : 'None equipped · ${user.titleBadges.length} unlocked',
                style: AppTextStyles.bodySmall,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TitleBadgeScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Blocked cooks'),
              subtitle: Text(
                user.blockedUids.isEmpty
                    ? 'Unblock anyone here anytime'
                    : '${user.blockedUids.length} blocked · tap to unblock',
                style: AppTextStyles.bodySmall,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BlockedUsersScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('Privacy & Terms'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LegalScreen(),
                  ),
                );
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.person_off_outlined),
              title: const Text('Deactivate account'),
              subtitle: Text(
                'Delete your profile and sign out permanently',
                style: AppTextStyles.bodySmall,
              ),
              onTap: () async {
                final AuthService auth = context.read<AuthService>();
                final UserProvider profile = context.read<UserProvider>();
                final bool? confirmed = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext dialogContext) {
                    return AlertDialog(
                      title: const Text('Deactivate account?'),
                      content: const Text(
                        'This deletes your JUBU profile and username. '
                        'Google may ask you to sign in again to confirm.',
                      ),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () async {
                            // Reauth here so web Google popup stays allowed.
                            try {
                              await auth.reauthenticateForDeactivate();
                              if (dialogContext.mounted) {
                                Navigator.of(dialogContext).pop(true);
                              }
                            } catch (e) {
                              if (!dialogContext.mounted) {
                                return;
                              }
                              Navigator.of(dialogContext).pop(false);
                              final String detail = e is FirebaseAuthException
                                  ? (e.message ?? e.code)
                                  : e.toString();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Could not confirm account: $detail',
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            'Delete account',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ],
                    );
                  },
                );
                if (confirmed != true || !context.mounted) {
                  return;
                }
                Navigator.of(context).pop();
                try {
                  await auth.deactivateAccount(
                    deleteProfile: profile.deleteAccountData,
                  );
                } catch (e) {
                  if (!context.mounted) {
                    return;
                  }
                  // Profile may already be gone — still leave the session.
                  try {
                    await auth.signOut();
                  } catch (_) {}
                  if (!context.mounted) {
                    return;
                  }
                  final String detail = e is FirebaseAuthException
                      ? (e.message ?? e.code)
                      : e.toString();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Deactivate failed: $detail'),
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: AppColors.error),
              title: Text(
                'Sign out',
                style: AppTextStyles.body.copyWith(color: AppColors.error),
              ),
              onTap: () async {
                Navigator.of(context).pop();
                await context.read<AuthService>().signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom-tab profile mark. Matches the other outline icons unless a photo exists.
class _ProfileTabIcon extends StatelessWidget {
  const _ProfileTabIcon({required this.photoUrl});

  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    final ImageProvider<Object>? image = jubuAvatarProvider(photoUrl);
    if (image == null) {
      return const Icon(Icons.person_outline);
    }
    return Image(
      image: image,
      width: 24,
      height: 24,
      fit: BoxFit.cover,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return const Icon(Icons.person_outline);
      },
      frameBuilder: (
        BuildContext context,
        Widget child,
        int? frame,
        bool wasSynchronouslyLoaded,
      ) {
        if (frame == null) {
          return const SizedBox(
            width: 24,
            height: 24,
            child: Icon(Icons.person_outline),
          );
        }
        return ClipOval(
          child: SizedBox(width: 24, height: 24, child: child),
        );
      },
    );
  }
}

/// Circular profile avatar (network or local file path).
class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.photoUrl, this.radius = 12});

  final String photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ImageProvider<Object>? image = jubuAvatarProvider(photoUrl);

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.surfaceMuted,
      foregroundImage: image,
      child: image == null
          ? Icon(
              Icons.person,
              size: radius,
              color: AppColors.textSecondary,
            )
          : null,
    );
  }
}

/// Spinning restaurant (fork & knife) mark for pull / load-more.
class _ForkKnifeLoader extends StatefulWidget {
  const _ForkKnifeLoader({this.active = true});

  final bool active;

  @override
  State<_ForkKnifeLoader> createState() => _ForkKnifeLoaderState();
}

class _ForkKnifeLoaderState extends State<_ForkKnifeLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.active) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _ForkKnifeLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: RotationTransition(
          turns: _controller,
          child: const Icon(
            Icons.restaurant,
            size: 32,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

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

/// Feed card: photo + meta (home) or photo-only (explore).
class _RecipeMetaCard extends StatelessWidget {
  const _RecipeMetaCard({
    required this.recipe,
    this.wide = false,
    this.photoOnly = false,
  });

  final RecipeModel recipe;
  final bool wide;
  final bool photoOnly;

  Widget _cover() {
    final Widget photo = JubuPhoto(
      url: recipe.imageUrl,
      fillerKey: recipe.id,
    );
    if (recipe.isPublic) {
      return photo;
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        photo,
        const Positioned(
          left: 4,
          top: 4,
          child: _PrivateMark(),
        ),
      ],
    );
  }

  Future<void> _openDetail(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: recipe),
      ),
    );
  }

  String get _timeDifficultyLine {
    final int prep = recipe.prepTimeMinutes < 0 ? 0 : recipe.prepTimeMinutes;
    final int cook = recipe.cookTimeMinutes > 0
        ? recipe.cookTimeMinutes
        : (recipe.cookingTimeMinutes < 0 ? 0 : recipe.cookingTimeMinutes);
    final StringBuffer buf = StringBuffer();
    if (prep > 0) {
      buf.write('Prep ${prep}m');
    }
    if (cook > 0) {
      if (buf.isNotEmpty) {
        buf.write(' · ');
      }
      buf.write('Cook ${cook}m');
    }
    if (buf.isEmpty) {
      final int total =
          recipe.cookingTimeMinutes < 0 ? 0 : recipe.cookingTimeMinutes;
      buf.write('${total}m');
    }
    buf.write(' · ${recipe.difficulty.label}');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (photoOnly) {
      final int totalMins = recipe.cookingTimeMinutes < 0
          ? 0
          : recipe.cookingTimeMinutes;
      return Material(
        color: AppColors.cardBackground,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetail(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _cover()),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 5),
                child: Text(
                  '${totalMins}m · ${recipe.difficulty.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final double photoHeight = wide ? 280 : 110;

    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max,
          children: <Widget>[
            SizedBox(
              height: photoHeight,
              width: double.infinity,
              child: _cover(),
            ),
            Padding(
              padding: EdgeInsets.all(wide ? 14 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    recipe.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.subtitle.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _timeDifficultyLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                      if (recipe.authorTitle != null &&
                          recipe.authorTitle!.trim().isNotEmpty)
                        Text(
                          recipe.authorTitle!,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: AppColors.swapHighlight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        recipe.satisfactionScore.toStringAsFixed(1),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.swapHighlight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (recipe.authorId.trim().isEmpty) {
                              return;
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CookProfileScreen(
                                  authorId: recipe.authorId,
                                  fallbackUsername: recipe.username,
                                ),
                              ),
                            );
                          },
                          child: Text(
                            '@${recipe.username}',
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.right,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (recipe.description.trim().isNotEmpty ||
                      recipe.hashtagsLine.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    _ExpandableDescription(
                      text: recipe.description,
                      hashtags: recipe.hashtagsLine,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Description (~2 lines) with More on the right of line 2.
/// Hashtags expand together with More (no spaces between tags).
class _ExpandableDescription extends StatefulWidget {
  const _ExpandableDescription({
    required this.text,
    required this.hashtags,
  });

  final String text;
  final String hashtags;

  @override
  State<_ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<_ExpandableDescription> {
  bool _expanded = false;

  bool _exceedsTwoLines(double maxWidth, TextStyle style) {
    final String body = widget.text.trim();
    if (body.isEmpty) {
      return widget.hashtags.isNotEmpty;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(text: body, style: style),
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    return painter.didExceedMaxLines || widget.hashtags.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle bodyStyle = AppTextStyles.bodySmall;
    final TextStyle moreStyle = AppTextStyles.bodySmall.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w700,
    );
    final TextStyle tagStyle = AppTextStyles.bodySmall.copyWith(
      color: AppColors.secondary,
      fontWeight: FontWeight.w600,
    );

    if (_expanded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.text.trim().isNotEmpty)
            Text(widget.text, style: bodyStyle),
          if (widget.hashtags.isNotEmpty) ...<Widget>[
            if (widget.text.trim().isNotEmpty) const SizedBox(height: 4),
            Text(widget.hashtags, style: tagStyle),
          ],
          GestureDetector(
            onTap: () => setState(() => _expanded = false),
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('Less', style: moreStyle),
              ),
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool showMore =
            _exceedsTwoLines(constraints.maxWidth, bodyStyle);
        final String preview = widget.text.trim().isEmpty
            ? widget.hashtags
            : widget.text;

        return Stack(
          children: <Widget>[
            Text(
              preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: widget.text.trim().isEmpty ? tagStyle : bodyStyle,
            ),
            if (showMore)
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: () => setState(() => _expanded = true),
                  child: Container(
                    padding: const EdgeInsets.only(left: 10),
                    color: AppColors.cardBackground,
                    child: Text('More', style: moreStyle),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Shared pull-to-refresh + bottom load-more with fork/knife spinner.
mixin _UtensilScrollLoading<T extends StatefulWidget> on State<T> {
  /// Page size should be a multiple of 3 for Explore's 3-column grid.
  int get utensilPageSize => 9;

  final ScrollController utensilScrollController = ScrollController();
  bool utensilLoadingMore = false;
  late int utensilVisibleCount = utensilPageSize;

  @override
  void initState() {
    super.initState();
    utensilVisibleCount = utensilPageSize;
    utensilScrollController.addListener(_onUtensilScroll);
  }

  @override
  void dispose() {
    utensilScrollController.removeListener(_onUtensilScroll);
    utensilScrollController.dispose();
    super.dispose();
  }

  int get utensilTotalCount => 0;

  void utensilResetPage() {
    utensilVisibleCount = utensilPageSize;
  }

  List<E> utensilPageOf<E>(List<E> all) {
    if (all.length <= utensilVisibleCount) {
      return all;
    }
    return all.sublist(0, utensilVisibleCount);
  }

  void _onUtensilScroll() {
    if (!utensilScrollController.hasClients || utensilLoadingMore) {
      return;
    }
    final position = utensilScrollController.position;
    if (position.pixels >= position.maxScrollExtent - 180) {
      _runLoadMore();
    }
  }

  /// If the grid does not fill the screen, keep fetching until it can scroll
  /// (or until everything is loaded).
  void utensilFillIfShort() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || utensilLoadingMore) {
        return;
      }
      if (utensilVisibleCount >= utensilTotalCount) {
        return;
      }
      if (!utensilScrollController.hasClients) {
        return;
      }
      final double extent = utensilScrollController.position.maxScrollExtent;
      if (extent <= 8) {
        _runLoadMore();
      }
    });
  }

  Future<void> _runLoadMore() async {
    final int total = utensilTotalCount;
    if (utensilLoadingMore || utensilVisibleCount >= total) {
      return;
    }
    setState(() => utensilLoadingMore = true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) {
      return;
    }
    setState(() {
      utensilVisibleCount = utensilVisibleCount + utensilPageSize > total
          ? total
          : utensilVisibleCount + utensilPageSize;
      utensilLoadingMore = false;
    });
    utensilFillIfShort();
  }

  Future<void> Function()? get utensilOnRefresh => null;

  Future<void> utensilRefresh() async {
    final Future<void> Function()? extra = utensilOnRefresh;
    if (extra != null) {
      await extra();
    }
    if (mounted) {
      setState(utensilResetPage);
    }
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  Widget utensilRefreshControl() {
    return CupertinoSliverRefreshControl(
      onRefresh: utensilRefresh,
      builder: (
        BuildContext context,
        RefreshIndicatorMode refreshState,
        double pulledExtent,
        double refreshTriggerPullDistance,
        double refreshIndicatorExtent,
      ) {
        final bool spin = refreshState == RefreshIndicatorMode.refresh ||
            refreshState == RefreshIndicatorMode.armed ||
            refreshState == RefreshIndicatorMode.done;
        return _ForkKnifeLoader(active: spin);
      },
    );
  }
}

class _RecipeOnlyMetaGrid extends StatefulWidget {
  const _RecipeOnlyMetaGrid({
    required this.recipes,
    this.showingSamples = false,
  });

  final List<RecipeModel> recipes;
  final bool showingSamples;

  @override
  State<_RecipeOnlyMetaGrid> createState() => _RecipeOnlyMetaGridState();
}

class _RecipeOnlyMetaGridState extends State<_RecipeOnlyMetaGrid>
    with _UtensilScrollLoading<_RecipeOnlyMetaGrid> {
  final TextEditingController _search = TextEditingController();
  final Random _rng = Random();
  String _query = ''; 
  final Set<DietaryFlagKind> _dietaryFilters = <DietaryFlagKind>{};
  int? _maxTotalMinutes;
  List<UserModel> _cooks = const <UserModel>[];
  int _cookSearchGen = 0;
  List<RecipeModel> _ordered = const <RecipeModel>[];
  String _orderKey = '';
  List<String> _savedIds = const <String>[];
  bool _orderLoaded = false;

  static const String _orderPrefsKey = 'explore_recipe_order_v1';

  /// 7 full rows × 3 columns (not 20 — incomplete last row).
  @override
  int get utensilPageSize => 21;

  @override
  int get utensilTotalCount => _visibleRecipes().length;

  @override
  Future<void> Function()? get utensilOnRefresh => _showNewRecipes;

  @override
  void initState() {
    super.initState();
    _restoreOrder();
  }

  Future<void> _restoreOrder() async {
    List<String> ids = const <String>[];
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      ids = prefs.getStringList(_orderPrefsKey) ?? const <String>[];
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() {
      _savedIds = ids;
      _orderLoaded = true;
    });
  }

  Future<void> _writeOrder(List<String> ids) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_orderPrefsKey, ids);
    } catch (_) {}
  }

  String _sortedIdsKey(List<RecipeModel> list) {
    final List<String> ids =
        list.map((RecipeModel r) => r.id).toList(growable: true)..sort();
    return ids.join(',');
  }

  List<RecipeModel> _orderFromSaved(List<RecipeModel> all) {
    final Map<String, RecipeModel> byId = <String, RecipeModel>{
      for (final RecipeModel recipe in all) recipe.id: recipe,
    };
    final List<RecipeModel> kept = <RecipeModel>[];
    final Set<String> used = <String>{};
    for (final String id in _savedIds) {
      final RecipeModel? recipe = byId[id];
      if (recipe != null && used.add(recipe.id)) {
        kept.add(recipe);
      }
    }
    final List<RecipeModel> rest = all
        .where((RecipeModel recipe) => !used.contains(recipe.id))
        .toList();
    if (_savedIds.isEmpty) {
      rest.shuffle(_rng);
    } else {
      rest.sort(
        (RecipeModel a, RecipeModel b) => a.id.compareTo(b.id),
      );
    }
    return <RecipeModel>[...kept, ...rest];
  }

  /// Pull down: recipes that were not on screen move to the front.
  Future<void> _showNewRecipes() async {
    final List<RecipeModel> matching = _computeFiltered();
    final Set<String> matchIds =
        matching.map((RecipeModel recipe) => recipe.id).toSet();
    final List<RecipeModel> onScreen = _presentedRecipes();
    final int shown = utensilVisibleCount < onScreen.length
        ? utensilVisibleCount
        : onScreen.length;
    final Set<String> seen = onScreen
        .take(shown)
        .map((RecipeModel recipe) => recipe.id)
        .toSet();
    final List<RecipeModel> fresh = matching
        .where((RecipeModel recipe) => !seen.contains(recipe.id))
        .toList()
      ..shuffle(_rng);
    final List<RecipeModel> already = matching
        .where((RecipeModel recipe) => seen.contains(recipe.id))
        .toList()
      ..shuffle(_rng);
    final List<RecipeModel> others = _ordered
        .where((RecipeModel recipe) => !matchIds.contains(recipe.id))
        .toList();
    final List<RecipeModel> next = fresh.isEmpty
        ? (List<RecipeModel>.of(matching)..shuffle(_rng))
        : <RecipeModel>[...fresh, ...already];
    final List<RecipeModel> merged = <RecipeModel>[...next, ...others];
    setState(() {
      _ordered = merged;
      _orderKey = _sortedIdsKey(widget.recipes);
      utensilResetPage();
    });
    if (utensilScrollController.hasClients) {
      utensilScrollController.jumpTo(0);
    }
    await _writeOrder(merged.map((RecipeModel recipe) => recipe.id).toList());
  }

  /// Keep the saved order. New catalog items wait at the end until a refresh.
  void _syncOrdered(List<RecipeModel> all) {
    if (!_orderLoaded) {
      return;
    }
    final String key = _sortedIdsKey(all);
    final Map<String, RecipeModel> byId = <String, RecipeModel>{
      for (final RecipeModel recipe in all) recipe.id: recipe,
    };
    if (_ordered.isNotEmpty && key == _orderKey) {
      _ordered = _ordered
          .where((RecipeModel recipe) => byId.containsKey(recipe.id))
          .map((RecipeModel recipe) => byId[recipe.id]!)
          .toList(growable: false);
      return;
    }
    if (_ordered.isEmpty) {
      _ordered = _orderFromSaved(all);
      _orderKey = key;
      if (_savedIds.isEmpty && _ordered.isNotEmpty) {
        final List<String> ids =
            _ordered.map((RecipeModel recipe) => recipe.id).toList();
        _savedIds = ids;
        _writeOrder(ids);
      }
      return;
    }
    _orderKey = key;
    final List<RecipeModel> kept = _ordered
        .where((RecipeModel recipe) => byId.containsKey(recipe.id))
        .map((RecipeModel recipe) => byId[recipe.id]!)
        .toList();
    final Set<String> keptIds =
        kept.map((RecipeModel recipe) => recipe.id).toSet();
    final List<RecipeModel> added = all
        .where((RecipeModel recipe) => !keptIds.contains(recipe.id))
        .toList()
      ..sort((RecipeModel a, RecipeModel b) => a.id.compareTo(b.id));
    _ordered = <RecipeModel>[...kept, ...added];
    _writeOrder(_ordered.map((RecipeModel recipe) => recipe.id).toList());
  }

  List<RecipeModel> _visibleRecipes() {
    final Set<String> allowed =
        _computeFiltered().map((RecipeModel recipe) => recipe.id).toSet();
    return _ordered
        .where((RecipeModel recipe) => allowed.contains(recipe.id))
        .toList(growable: false);
  }

  /// Saved order, then preference matches in front and skipped foods behind.
  List<RecipeModel> _presentedRecipes() {
    return recommendRecipes(
      recipes: _visibleRecipes(),
      preferredCuisines:
          context.read<UserProvider>().currentUser.preferredCuisines,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _searchCooks(String raw) async {
    final int generation = ++_cookSearchGen;
    final String prefix =
        raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    if (prefix.isEmpty) {
      if (mounted) {
        setState(() => _cooks = const <UserModel>[]);
      }
      return;
    }
    try {
      final List<UserModel> cooks =
          await UserService.instance.searchByUsernamePrefix(prefix);
      if (!mounted || generation != _cookSearchGen) {
        return;
      }
      setState(() => _cooks = cooks);
    } catch (_) {
      if (!mounted || generation != _cookSearchGen) {
        return;
      }
      setState(() => _cooks = const <UserModel>[]);
    }
  }

  void _toggleDietaryFilter(DietaryFlagKind kind) {
    setState(() {
      utensilResetPage();
      if (_dietaryFilters.contains(kind)) {
        _dietaryFilters.remove(kind);
      } else {
        _dietaryFilters.add(kind);
      }
    });
  }

  void _setMaxMinutes(int? minutes) {
    setState(() {
      utensilResetPage();
      _maxTotalMinutes = _maxTotalMinutes == minutes ? null : minutes;
    });
  }

  List<RecipeModel> _computeFiltered() {
    final String q = _query.trim().toLowerCase();
    return widget.recipes.where((RecipeModel r) {
      if (!r.dietaryFlags.matchesAll(_dietaryFilters)) {
        return false;
      }
      if (_maxTotalMinutes != null &&
          r.cookingTimeMinutes > _maxTotalMinutes!) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      final String tags = r.hashtags.join(' ').toLowerCase();
      return r.title.toLowerCase().contains(q) ||
          r.username.toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          tags.contains(q) ||
          r.dietaryFlags.matchesSearchQuery(q) ||
          r.difficulty.label.toLowerCase().contains(q);
    }).toList();
  }

  String get _emptyMessage {
    final bool hasQuery = _query.trim().isNotEmpty;
    final bool hasFilters =
        _dietaryFilters.isNotEmpty || _maxTotalMinutes != null;
    if (!hasQuery && !hasFilters) {
      return 'No recipes yet.';
    }
    if (hasFilters && !hasQuery) {
      return 'No recipes match these filters.';
    }
    if (hasFilters) {
      return 'No recipes or cooks match “$_query” with these filters.';
    }
    return 'No recipes or cooks match “$_query”.';
  }

  @override
  Widget build(BuildContext context) {
    if (!_orderLoaded) {
      return const Center(child: _ForkKnifeLoader(active: true));
    }
    _syncOrdered(widget.recipes);
    final List<RecipeModel> recipes = recommendRecipes(
      recipes: _visibleRecipes(),
      preferredCuisines:
          context.watch<UserProvider>().currentUser.preferredCuisines,
    );
    // Do not auto-fill all pages — scroll down should append the next 21.
    final List<RecipeModel> page = utensilPageOf(recipes);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _search,
            style: AppTextStyles.body,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search recipes, cooks, tags, diets…',
              hintStyle: AppTextStyles.bodySmall,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        setState(() {
                          _query = '';
                          _cooks = const <UserModel>[];
                        });
                        _cookSearchGen++;
                      },
                    ),
              filled: true,
              fillColor: AppColors.cardBackground,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (String value) {
              setState(() {
                _query = value;
                utensilResetPage();
              });
              _searchCooks(value);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                ...<int>[15, 30, 45, 60].map((int mins) {
                  final bool selected = _maxTotalMinutes == mins;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        '≤${mins}m',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: selected
                              ? AppColors.onPrimary
                              : AppColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                      selected: selected,
                      selectedColor: AppColors.swapHighlight,
                      checkmarkColor: AppColors.onPrimary,
                      backgroundColor: AppColors.cardBackground,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) => _setMaxMinutes(mins),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              // Suggested keywords only — later ranked from user taste prefs.
              children: ExploreDietarySuggestions.forUser(
                preferredCuisines:
                    context.watch<UserProvider>().currentUser.preferredCuisines,
              ).map((DietaryFlagKind kind) {
                final bool selected = _dietaryFilters.contains(kind);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(
                      kind.info.shortLabel,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: selected
                            ? AppColors.onPrimary
                            : AppColors.textPrimary,
                        fontSize: 12,
                      ),
                    ),
                    selected: selected,
                    selectedColor: AppColors.secondary,
                    checkmarkColor: AppColors.onPrimary,
                    backgroundColor: AppColors.cardBackground,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => _toggleDietaryFilter(kind),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  DietaryDisclaimer.banner,
                  style: AppTextStyles.bodySmall.copyWith(fontSize: 11),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(left: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DietaryGuideScreen(),
                    ),
                  );
                },
                child: const Text('Learn more'),
              ),
            ],
          ),
        ),
        if (widget.showingSamples)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(
              'Sample recipes, until more cooks post.',
              style: AppTextStyles.bodySmall,
            ),
          ),
        Expanded(
          child: CustomScrollView(
            controller: utensilScrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: <Widget>[
              utensilRefreshControl(),
              if (_query.trim().isNotEmpty && _cooks.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: Text('Cooks', style: AppTextStyles.subtitle),
                  ),
                ),
              if (_query.trim().isNotEmpty && _cooks.isNotEmpty)
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      final UserModel cook = _cooks[index];
                      final String handle = cook.username.trim().isEmpty
                          ? 'cook'
                          : cook.username.trim();
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.surfaceMuted,
                          backgroundImage: jubuAvatarProvider(cook.photoUrl),
                          child: cook.photoUrl.trim().isEmpty
                              ? Text(
                                  handle[0].toUpperCase(),
                                  style: AppTextStyles.body,
                                )
                              : null,
                        ),
                        title: Text('@$handle', style: AppTextStyles.body),
                        subtitle: cook.equippedTitle != null &&
                                cook.equippedTitle!.trim().isNotEmpty
                            ? Text(
                                cook.equippedTitle!,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.secondary,
                                ),
                              )
                            : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CookProfileScreen(
                                authorId: cook.uid,
                                fallbackUsername: handle,
                              ),
                            ),
                          );
                        },
                      );
                    },
                    childCount: _cooks.length,
                  ),
                ),
              if (recipes.isEmpty && _cooks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      _emptyMessage,
                      style: AppTextStyles.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.all(2),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 2,
                      crossAxisSpacing: 2,
                      // Square photo + one short meta line under it.
                      childAspectRatio: 0.78,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        return _RecipeMetaCard(
                          recipe: page[index],
                          photoOnly: true,
                        );
                      },
                      childCount: page.length,
                    ),
                  ),
                ),
              if (utensilLoadingMore)
                const SliverToBoxAdapter(child: _ForkKnifeLoader()),
            ],
          ),
        ),
      ],
    );
  }
}

class _FriendsFeedView extends StatelessWidget {
  const _FriendsFeedView({
    required this.recipes,
    this.showingSamples = false,
    this.onRefresh,
  });

  final List<RecipeModel> recipes;
  final bool showingSamples;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    if (recipes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No recipes to recommend yet.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showingSamples)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              'Sample recipes, until more cooks post.',
              style: AppTextStyles.bodySmall,
            ),
          ),
        Expanded(
          child: _RecipeOnlyMetaList(
            recipes: recipes,
            onRefresh: onRefresh,
          ),
        ),
      ],
    );
  }
}

class _RecipeOnlyMetaList extends StatefulWidget {
  const _RecipeOnlyMetaList({
    required this.recipes,
    this.onRefresh,
  });

  final List<RecipeModel> recipes;
  final Future<void> Function()? onRefresh;

  @override
  State<_RecipeOnlyMetaList> createState() => _RecipeOnlyMetaListState();
}

class _RecipeOnlyMetaListState extends State<_RecipeOnlyMetaList>
    with _UtensilScrollLoading<_RecipeOnlyMetaList> {
  @override
  Future<void> Function()? get utensilOnRefresh => widget.onRefresh;

  @override
  int get utensilTotalCount => widget.recipes.length;

  @override
  void didUpdateWidget(covariant _RecipeOnlyMetaList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipes.length != widget.recipes.length) {
      utensilResetPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<RecipeModel> page = utensilPageOf(widget.recipes);
    utensilFillIfShort();
    return CustomScrollView(
      controller: utensilScrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        utensilRefreshControl(),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RecipeMetaCard(
                    recipe: page[index],
                    wide: true,
                  ),
                );
              },
              childCount: page.length,
            ),
          ),
        ),
        if (utensilLoadingMore)
          const SliverToBoxAdapter(child: _ForkKnifeLoader()),
      ],
    );
  }
}

class _MyLogView extends StatelessWidget {
  const _MyLogView({required this.recipes});

  final List<RecipeModel> recipes;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final String handle =
        user.username.trim().isEmpty ? 'chef' : user.username.trim();
    final String? title = user.equippedTitle?.trim();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  _ProfileAvatar(photoUrl: user.photoUrl, radius: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '@$handle',
                          style: AppTextStyles.subtitle.copyWith(fontSize: 18),
                        ),
                        if (title != null && title.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            title,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          '${recipes.length} cook log'
                          '${recipes.length == 1 ? '' : 's'}',
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FollowCountsBar(
                profileUid: user.uid,
                followerUids: user.followerUids,
                followingUids: user.followingUids,
              ),
            ],
          ),
        ),
        Expanded(
          child: recipes.isEmpty
              ? Center(
                  child: Text(
                    'No cook logs yet.\nTap + to add one.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall,
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(2),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 2,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: recipes.length,
                  itemBuilder: (BuildContext context, int index) {
                    return _RecipeMetaCard(
                      recipe: recipes[index],
                      photoOnly: true,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

