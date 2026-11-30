import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/services/user_service.dart';
import '../../auth/views/onboarding_screen.dart';
import '../../debug/views/debug_hub_screen.dart';
import '../../messages/services/message_service.dart';
import '../../messages/views/messages_screen.dart';
import '../../notifications/services/notification_service.dart';
import '../../notifications/views/notifications_screen.dart';
import '../models/recipe_model.dart';
import '../services/mock_recipe_service.dart';
import '../services/recipe_service.dart';
import '../services/storage_service.dart';
import 'create_recipe_screen.dart';
import 'cook_profile_screen.dart';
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
  int _unreadChats = 0;
  String? _unreadListenUid;
  StreamSubscription<int>? _unreadSub;

  @override
  void initState() {
    super.initState();
    _recipesSub = RecipeService.instance.getRecipesStream().listen(
      (List<RecipeModel> list) async {
        if (!_seedAttempted) {
          _seedAttempted = true;
          try {
            await RecipeService.instance.seedInitialDataIfEmpty();
          } catch (_) {
            if (list.isEmpty && mounted) {
              setState(() => _useMock = true);
            }
          }
        }
        if (!_seedCleanupAttempted) {
          _seedCleanupAttempted = true;
          try {
            await RecipeService.instance.cleanupDuplicateSeedPosts();
          } catch (_) {}
        }
        if (!mounted) {
          return;
        }
        if (list.isEmpty && _useMock) {
          return;
        }
        setState(() {
          _useMock = false;
          _recipes = list;
        });
        await _loadMyRecipes();
      },
      onError: (Object _) {
        if (mounted) {
          setState(() => _useMock = true);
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
      _unreadChats = 0;
      return;
    }
    _unreadSub = MessageService.instance.watchUnreadCount(uid).listen(
      (int count) {
        if (!mounted || _unreadChats == count) {
          return;
        }
        setState(() => _unreadChats = count);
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

  @override
  Widget build(BuildContext context) {
    final List<String> following =
        context.watch<UserProvider>().currentUser.followingUids;
    final String myUid =
        context.watch<UserProvider>().currentUser.uid;
    final List<RecipeModel> recipes =
        _useMock ? MockRecipeService.getRecipes() : _recipes;
    // Explore = discovery of others (search included via same list).
    final List<RecipeModel> exploreRecipes = recipes
        .where((RecipeModel r) => myUid.isEmpty || r.authorId != myUid)
        .toList(growable: false);
    final List<RecipeModel> friendsRecipes = recipes
        .where((RecipeModel r) => following.contains(r.authorId))
        .toList(growable: false);
    final List<RecipeModel> sampleRecipes = MockRecipeService.getRecipes()
        .where(
          (RecipeModel r) => r.authorId != MockRecipeService.currentUserId,
        )
        .toList(growable: false);
    final bool showSampleFriends = friendsRecipes.isEmpty;
    final bool showSampleExplore = exploreRecipes.isEmpty;
    final List<RecipeModel> myRecipes =
        _useMock ? MockRecipeService.getMyRecipes() : _myRecipes;
    final photoUrl =
        context.watch<UserProvider>().currentUser.photoUrl.trim();
    _listenForUnreadChats(myUid);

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
          title: Text(
            'JUBU',
            style: AppTextStyles.title.copyWith(color: AppColors.onPrimary),
          ),
          actions: <Widget>[
            StreamBuilder<int>(
              stream: myUid.isEmpty
                  ? Stream<int>.value(0)
                  : NotificationService.instance.watchUnreadCount(myUid),
              builder: (BuildContext context, AsyncSnapshot<int> snap) {
                final int unread = snap.data ?? 0;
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
                  recipes: showSampleFriends ? sampleRecipes : friendsRecipes,
                  showingSamples: showSampleFriends,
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
                        isLabelVisible: _unreadChats > 0,
                        label: Text(
                          _unreadChats > 9 ? '9+' : '$_unreadChats',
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
              secondary: const Icon(Icons.chat_bubble_outline),
              title: const Text('Push: messages'),
              subtitle: Text(
                'Lock-screen alert when someone messages you (off by default)',
                style: AppTextStyles.bodySmall,
              ),
              value: user.pushMessages,
              activeThumbColor: AppColors.primary,
              onChanged: (bool value) async {
                final bool saved = await context
                    .read<UserProvider>()
                    .updatePreferences(pushMessages: value);
                if (!saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save notification setting.'),
                    ),
                  );
                }
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.person_add_alt_1_outlined),
              title: const Text('Push: follows'),
              subtitle: Text(
                'Lock-screen alert when someone follows you (off by default)',
                style: AppTextStyles.bodySmall,
              ),
              value: user.pushFollows,
              activeThumbColor: AppColors.primary,
              onChanged: (bool value) async {
                final bool saved = await context
                    .read<UserProvider>()
                    .updatePreferences(pushFollows: value);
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
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text('Title badge', style: AppTextStyles.subtitle),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Shown next to @${user.username} on your posts',
                style: AppTextStyles.bodySmall,
              ),
            ),
            ListTile(
              title: const Text('None'),
              trailing: user.equippedTitle == null
                  ? const Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () async {
                final bool saved = await context
                    .read<UserProvider>()
                    .setEquippedTitle(null);
                if (!saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save your profile.'),
                    ),
                  );
                }
              },
            ),
            ...user.titleBadges.map(
              (String badge) => ListTile(
                title: Text(badge),
                trailing: user.equippedTitle == badge
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () async {
                  final bool saved = await context
                      .read<UserProvider>()
                      .setEquippedTitle(badge);
                  if (!saved && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not save your profile.'),
                      ),
                    );
                  }
                },
              ),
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
    final ImageProvider<Object>? image = _profileImage(photoUrl);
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

ImageProvider<Object>? _profileImage(String photoUrl) {
  final String url = photoUrl.trim();
  if (url.isEmpty) {
    return null;
  }
  if (url.startsWith('http')) {
    return NetworkImage(url);
  }
  final File file = File(url);
  if (!file.existsSync()) {
    return null;
  }
  return FileImage(file);
}

/// Circular profile avatar (network or local file path).
class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.photoUrl, this.radius = 12});

  final String photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final String url = photoUrl.trim();
    ImageProvider<Object>? image;
    if (url.isNotEmpty) {
      if (url.startsWith('http')) {
        image = NetworkImage(url);
      } else {
        final File file = File(url);
        if (file.existsSync()) {
          image = FileImage(file);
        }
      }
    }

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
    final url = recipe.imageUrl;
    if (!url.startsWith('http')) {
      final file = File(url);
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover, width: double.infinity);
      }
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
        return ColoredBox(
          color: AppColors.surfaceMuted,
          child: Icon(Icons.restaurant, color: AppColors.textSecondary),
        );
      },
    );
  }

  Future<void> _openDetail(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: recipe),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (photoOnly) {
      return Material(
        color: AppColors.cardBackground,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetail(context),
          child: AspectRatio(
            aspectRatio: 1,
            child: _cover(),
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
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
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
  final ScrollController utensilScrollController = ScrollController();
  bool utensilLoadingMore = false;

  @override
  void initState() {
    super.initState();
    utensilScrollController.addListener(_onUtensilScroll);
  }

  @override
  void dispose() {
    utensilScrollController.removeListener(_onUtensilScroll);
    utensilScrollController.dispose();
    super.dispose();
  }

  void _onUtensilScroll() {
    if (!utensilScrollController.hasClients || utensilLoadingMore) {
      return;
    }
    final position = utensilScrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _runLoadMore();
    }
  }

  Future<void> _runLoadMore() async {
    setState(() => utensilLoadingMore = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      setState(() => utensilLoadingMore = false);
    }
  }

  Future<void> utensilRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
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
  String _query = '';
  List<UserModel> _cooks = const <UserModel>[];
  int _cookSearchGen = 0;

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

  List<RecipeModel> get _filtered {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) {
      return widget.recipes;
    }
    return widget.recipes.where((RecipeModel r) {
      final String tags = r.hashtags.join(' ').toLowerCase();
      return r.title.toLowerCase().contains(q) ||
          r.username.toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          tags.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<RecipeModel> recipes = _filtered;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _search,
            style: AppTextStyles.body,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search recipes, cooks, tags…',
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
              setState(() => _query = value);
              _searchCooks(value);
            },
          ),
        ),
        if (widget.showingSamples)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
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
                          backgroundImage: cook.photoUrl.trim().isNotEmpty
                              ? NetworkImage(cook.photoUrl)
                              : null,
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
                      _query.trim().isEmpty
                          ? 'No recipes yet.'
                          : 'No recipes or cooks match “$_query”.',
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
                      childAspectRatio: 1,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        return _RecipeMetaCard(
                          recipe: recipes[index],
                          photoOnly: true,
                        );
                      },
                      childCount: recipes.length,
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
  });

  final List<RecipeModel> recipes;
  final bool showingSamples;

  @override
  Widget build(BuildContext context) {
    if (recipes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Follow cooks from a recipe detail page.\nTheir posts show up here.',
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
              'Sample recipes, until you follow cooks.',
              style: AppTextStyles.bodySmall,
            ),
          ),
        Expanded(child: _RecipeOnlyMetaList(recipes: recipes)),
      ],
    );
  }
}

class _RecipeOnlyMetaList extends StatefulWidget {
  const _RecipeOnlyMetaList({required this.recipes});

  final List<RecipeModel> recipes;

  @override
  State<_RecipeOnlyMetaList> createState() => _RecipeOnlyMetaListState();
}

class _RecipeOnlyMetaListState extends State<_RecipeOnlyMetaList>
    with _UtensilScrollLoading<_RecipeOnlyMetaList> {
  @override
  Widget build(BuildContext context) {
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
                    recipe: widget.recipes[index],
                    wide: true,
                  ),
                );
              },
              childCount: widget.recipes.length,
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
                    childAspectRatio: 1,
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

