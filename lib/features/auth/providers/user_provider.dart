import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../notifications/services/notification_service.dart';
import '../../notifications/services/push_messaging_service.dart';
import '../../recipe/services/recipe_service.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';

/// Signed-in profile. Loaded from and saved to Firestore `users/{uid}`.
class UserProvider extends ChangeNotifier {
  UserProvider() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  StreamSubscription<User?>? _authSub;
  StreamSubscription<UserModel?>? _followSub;
  int _generation = 0;

  UserModel _currentUser = UserModel(
    uid: '',
    username: '',
    email: '',
    photoUrl: '',
  );

  String? _readyUid;
  String? loadError;
  bool _profileMissing = false;

  UserModel get currentUser => _currentUser;

  /// True when Firestore has no usable username yet → show onboarding.
  bool get needsProfileSetup => _profileMissing;

  bool isReadyFor(String uid) => _readyUid == uid && loadError == null;

  bool isFollowing(String authorId) =>
      _currentUser.followingUids.contains(authorId);

  /// Clears a follow that exists on only one of the two lists.
  Future<void> alignFollowLink(String authorId) async {
    if (authorId.isEmpty ||
        authorId == _currentUser.uid ||
        _currentUser.uid.isEmpty) {
      return;
    }
    try {
      final UserModel? updated = await UserService.instance.alignFollowLink(
        myUid: _currentUser.uid,
        targetUid: authorId,
      );
      if (updated == null ||
          (_sameIds(updated.followingUids, _currentUser.followingUids) &&
              _sameIds(updated.followerUids, _currentUser.followerUids))) {
        return;
      }
      _currentUser = _currentUser.copyWith(
        followingUids: updated.followingUids,
        followerUids: updated.followerUids,
      );
      notifyListeners();
    } catch (_) {}
  }

  bool isBlocked(String authorId) =>
      _currentUser.blockedUids.contains(authorId);

  @override
  void dispose() {
    _authSub?.cancel();
    _followSub?.cancel();
    super.dispose();
  }

  Future<void> retry() {
    return _onAuth(FirebaseAuth.instance.currentUser);
  }

  Future<void> _onAuth(User? firebaseUser) async {
    final int generation = ++_generation;
    loadError = null;
    if (firebaseUser == null) {
      _followSub?.cancel();
      _followSub = null;
      _readyUid = null;
      _profileMissing = false;
      notifyListeners();
      return;
    }

    try {
      final UserModel? existing =
          await UserService.instance.fetch(firebaseUser.uid);
      if (generation != _generation) {
        return;
      }
      if (existing == null || existing.username.trim().isEmpty) {
        _currentUser = existing ??
            UserService.instance.defaultFor(firebaseUser);
        _profileMissing = true;
      } else {
        _currentUser = existing;
        _profileMissing = false;
        try {
          final UserModel pruned =
              await UserService.instance.pruneMissingConnections(existing);
          if (generation == _generation) {
            _currentUser = pruned;
          }
        } catch (_) {}
      }
      if (generation != _generation) {
        return;
      }
      _readyUid = firebaseUser.uid;
      _listenFollowLists(firebaseUser.uid);
      // Register FCM token (push still opt-in via Settings).
      // ignore: unawaited_futures
      PushMessagingService.instance.startForUser(firebaseUser.uid);
    } catch (_) {
      if (generation != _generation) {
        return;
      }
      _readyUid = null;
      _profileMissing = false;
      loadError =
          'Could not load profile. Publish the users rule in Firestore, then retry.';
    }
    notifyListeners();
  }

  Future<bool> updatePreferences({
    bool? preferImperial,
    List<String>? preferredCuisines,
    String? username,
    String? photoUrl,
    String? equippedTitle,
    bool clearEquippedTitle = false,
    List<String>? titleBadges,
    List<String>? followingUids,
    List<String>? blockedUids,
    List<String>? pendingRatingIds,
    int? cookCount,
    bool? pushMessages,
    bool? pushFollows,
  }) async {
    final UserModel previous = _currentUser;
    final String? previousUsername =
        username != null ? previous.username : null;
    _currentUser = _currentUser.copyWith(
      preferImperial: preferImperial,
      preferredCuisines: preferredCuisines,
      username: username,
      photoUrl: photoUrl,
      equippedTitle: equippedTitle,
      clearEquippedTitle: clearEquippedTitle,
      titleBadges: titleBadges,
      followingUids: followingUids,
      blockedUids: blockedUids,
      pendingRatingIds: pendingRatingIds,
      cookCount: cookCount,
      pushMessages: pushMessages,
      pushFollows: pushFollows,
    );
    notifyListeners();
    final bool saved = await _persist(previousUsername: previousUsername);
    if (!saved) {
      _currentUser = previous;
      notifyListeners();
    } else if (_currentUser.username.trim().isNotEmpty) {
      _profileMissing = false;
      notifyListeners();
    }
    return saved;
  }

  Future<String?> checkUsername(String raw) async {
    final String? handle = UserService.normalizeUsername(raw);
    if (handle == null) {
      return 'Use 3–20 characters: letters, numbers, underscore.';
    }
    final bool ok = await UserService.instance.isUsernameAvailable(
      handle,
      excludingUid: _currentUser.uid,
    );
    if (!ok) {
      return 'That username is already taken.';
    }
    return null;
  }

  Future<bool> setEquippedTitle(String? title) {
    if (title == null) {
      return updatePreferences(clearEquippedTitle: true);
    }
    if (!_currentUser.titleBadges.contains(title)) {
      return Future<bool>.value(false);
    }
    return updatePreferences(equippedTitle: title);
  }

  Future<String?> unlockTitleBadge(String badge) async {
    final String clean = badge.trim();
    if (clean.isEmpty || _currentUser.titleBadges.contains(clean)) {
      return null;
    }
    final bool saved = await updatePreferences(
      titleBadges: <String>[..._currentUser.titleBadges, clean],
      equippedTitle: clean,
    );
    return saved ? clean : null;
  }

  Future<bool> addPendingRating(
    String recipeId, {
    String recipeTitle = '',
  }) async {
    if (_currentUser.pendingRatingIds.contains(recipeId)) {
      return true;
    }
    final bool saved = await updatePreferences(
      pendingRatingIds: <String>[..._currentUser.pendingRatingIds, recipeId],
    );
    if (saved) {
      try {
        await NotificationService.instance.createPendingRating(
          uid: _currentUser.uid,
          recipeId: recipeId,
          recipeTitle: recipeTitle,
        );
      } catch (_) {}
    }
    return saved;
  }

  Future<bool> clearPendingRating(String recipeId) async {
    if (!_currentUser.pendingRatingIds.contains(recipeId)) {
      return true;
    }
    return updatePreferences(
      pendingRatingIds: _currentUser.pendingRatingIds
          .where((String id) => id != recipeId)
          .toList(),
    );
  }

  /// Block a cook: hide their posts, close messages, and drop follows both ways.
  Future<bool> blockUser(String authorId) async {
    if (authorId.isEmpty ||
        authorId == _currentUser.uid ||
        _currentUser.uid.isEmpty) {
      return false;
    }
    if (_currentUser.blockedUids.contains(authorId)) {
      return true;
    }
    try {
      final UserModel updated =
          await UserService.instance.clearFollowLinksForBlock(
        myUid: _currentUser.uid,
        targetUid: authorId,
      );
      _currentUser = _currentUser.copyWith(
        followingUids: updated.followingUids,
        followerUids: updated.followerUids,
      );
      notifyListeners();
    } catch (_) {
      return false;
    }
    return updatePreferences(
      blockedUids: <String>[..._currentUser.blockedUids, authorId],
    );
  }

  void _listenFollowLists(String uid) {
    _followSub?.cancel();
    _followSub = UserService.instance.watch(uid).listen((UserModel? remote) {
      if (remote == null || remote.uid != _currentUser.uid) {
        return;
      }
      if (_sameIds(remote.followerUids, _currentUser.followerUids) &&
          _sameIds(remote.followingUids, _currentUser.followingUids)) {
        return;
      }
      _currentUser = _currentUser.copyWith(
        followerUids: List<String>.from(remote.followerUids),
        followingUids: List<String>.from(remote.followingUids),
      );
      notifyListeners();
    });
  }

  bool _sameIds(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  Future<bool> unblockUser(String authorId) async {
    if (!_currentUser.blockedUids.contains(authorId)) {
      return true;
    }
    return updatePreferences(
      blockedUids: _currentUser.blockedUids
          .where((String id) => id != authorId)
          .toList(),
    );
  }

  Future<bool> toggleFollow(String authorId) async {
    if (_currentUser.blockedUids.contains(authorId)) {
      return false;
    }
    if (authorId.isEmpty ||
        authorId == _currentUser.uid ||
        _currentUser.uid.isEmpty) {
      return false;
    }
    final bool wasFollowing = _currentUser.followingUids.contains(authorId);
    try {
      final UserModel updated = await UserService.instance.toggleFollowSymmetric(
        myUid: _currentUser.uid,
        targetUid: authorId,
      );
      _currentUser = _currentUser.copyWith(
        followingUids: updated.followingUids,
      );
      notifyListeners();
      if (!wasFollowing) {
        try {
          await NotificationService.instance.createFollow(
            recipientUid: authorId,
            actorId: _currentUser.uid,
            actorUsername: _currentUser.username,
          );
        } catch (_) {}
        await unlockTitleBadge(UserService.badgeFirstFollow);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> onRecipePublished() {
    return unlockTitleBadge(UserService.badgeFirstRecipe);
  }

  Future<String?> onCookRated() async {
    final int nextCount = _currentUser.cookCount + 1;
    final bool saved = await updatePreferences(cookCount: nextCount);
    if (!saved) {
      return null;
    }
    String? unlocked =
        await unlockTitleBadge(UserService.badgeFirstRating);
    if (nextCount >= 3) {
      final String? third =
          await unlockTitleBadge(UserService.badgeThreeCooks);
      unlocked ??= third;
    }
    return unlocked;
  }

  Future<void> deleteAccountData() async {
    if (_currentUser.uid.isEmpty) {
      return;
    }
    await RecipeService.instance.scheduleAuthorRecipesForDeletion(
      _currentUser.uid,
    );
    await UserService.instance.deleteProfile(_currentUser);
    _profileMissing = false;
    _readyUid = null;
  }

  Future<bool> _persist({String? previousUsername}) async {
    if (_currentUser.uid.isEmpty) {
      return false;
    }
    try {
      await UserService.instance.save(
        _currentUser,
        previousUsername: previousUsername,
      );
      if (previousUsername != null) {
        final String? handle =
            UserService.normalizeUsername(_currentUser.username);
        if (handle != null) {
          await RecipeService.instance.renameAuthorOnRecipes(
            _currentUser.uid,
            handle,
          );
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
