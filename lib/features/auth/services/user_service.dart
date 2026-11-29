import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

/// Firestore `users/{uid}` profile + unique `usernames/{handle}` claims.
class UserService {
  UserService._();

  static final UserService instance = UserService._();

  static const String badgeFirstRecipe = 'Weeknight Warrior';
  static const String badgeFirstRating = 'K-Banchan Craftsman';
  static const String badgeFirstFollow = 'Fusion Alchemist';
  static const String badgeThreeCooks = 'Trader Joe Explorer';

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _usernameDoc(String handle) =>
      _db.collection('usernames').doc(handle);

  /// Lowercase handle for uniqueness. Letters, numbers, underscore only.
  static String? normalizeUsername(String raw) {
    final String cleaned =
        raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    if (cleaned.length < 3 || cleaned.length > 20) {
      return null;
    }
    return cleaned;
  }

  Future<UserModel?> fetch(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap =
        await _userDoc(uid).get();
    final Map<String, dynamic>? data = snap.data();
    if (!snap.exists || data == null) {
      return null;
    }
    return UserModel.fromFirestore(uid, data);
  }

  /// True if no other account owns this handle.
  Future<bool> isUsernameAvailable(
    String raw, {
    String? excludingUid,
  }) async {
    final String? handle = normalizeUsername(raw);
    if (handle == null) {
      return false;
    }
    final DocumentSnapshot<Map<String, dynamic>> snap =
        await _usernameDoc(handle).get();
    if (!snap.exists) {
      return true;
    }
    final String owner = snap.data()?['uid'] as String? ?? '';
    return excludingUid != null && owner == excludingUid;
  }

  /// Saves profile and claims [user.username] uniquely.
  Future<void> save(UserModel user, {String? previousUsername}) async {
    final String? handle = normalizeUsername(user.username);
    if (handle == null) {
      throw StateError('Invalid username');
    }

    final String? previousHandle = previousUsername == null
        ? null
        : normalizeUsername(previousUsername);

    await _db.runTransaction((Transaction tx) async {
      final DocumentReference<Map<String, dynamic>> claimRef =
          _usernameDoc(handle);
      final bool releaseOld = previousHandle != null &&
          previousHandle.isNotEmpty &&
          previousHandle != handle;
      final DocumentReference<Map<String, dynamic>>? oldRef =
          releaseOld ? _usernameDoc(previousHandle!) : null;

      // All reads before any writes.
      final DocumentSnapshot<Map<String, dynamic>> claim =
          await tx.get(claimRef);
      final DocumentSnapshot<Map<String, dynamic>>? oldSnap =
          oldRef == null ? null : await tx.get(oldRef);

      if (claim.exists) {
        final String owner = claim.data()?['uid'] as String? ?? '';
        if (owner != user.uid) {
          throw StateError('Username taken');
        }
      } else {
        tx.set(claimRef, <String, dynamic>{'uid': user.uid});
      }

      if (oldRef != null &&
          oldSnap != null &&
          oldSnap.exists &&
          (oldSnap.data()?['uid'] as String? ?? '') == user.uid) {
        tx.delete(oldRef);
      }

      final UserModel toStore = user.copyWith(username: handle);
      tx.set(_userDoc(user.uid), toStore.toFirestore());
    });
  }

  /// Removes profile + username claim. Does not delete Auth user.
  /// Username delete is best-effort so a missing `usernames` rule cannot
  /// block account deactivation.
  Future<void> deleteProfile(UserModel user) async {
    final String? handle = normalizeUsername(user.username);
    await _userDoc(user.uid).delete();
    if (handle == null) {
      return;
    }
    try {
      await _usernameDoc(handle).delete();
    } catch (_) {}
  }

  /// Follow / unfollow both sides: my `followingUids` + their `followerUids`.
  /// Returns the updated local [UserModel] for [myUid] (following list only).
  Future<UserModel> toggleFollowSymmetric({
    required String myUid,
    required String targetUid,
  }) async {
    if (myUid.isEmpty || targetUid.isEmpty || myUid == targetUid) {
      throw StateError('Invalid follow');
    }

    return _db.runTransaction((Transaction tx) async {
      final DocumentReference<Map<String, dynamic>> meRef = _userDoc(myUid);
      final DocumentReference<Map<String, dynamic>> targetRef =
          _userDoc(targetUid);

      final DocumentSnapshot<Map<String, dynamic>> meSnap = await tx.get(meRef);
      final DocumentSnapshot<Map<String, dynamic>> targetSnap =
          await tx.get(targetRef);

      if (!meSnap.exists || meSnap.data() == null) {
        throw StateError('Your profile is missing');
      }
      if (!targetSnap.exists || targetSnap.data() == null) {
        throw StateError('User not found');
      }

      final UserModel me = UserModel.fromFirestore(myUid, meSnap.data()!);
      final UserModel target =
          UserModel.fromFirestore(targetUid, targetSnap.data()!);

      final List<String> myFollowing = List<String>.from(me.followingUids);
      final List<String> theirFollowers =
          List<String>.from(target.followerUids);

      final bool currentlyFollowing = myFollowing.contains(targetUid);
      if (currentlyFollowing) {
        myFollowing.remove(targetUid);
        theirFollowers.remove(myUid);
      } else {
        if (!myFollowing.contains(targetUid)) {
          myFollowing.add(targetUid);
        }
        if (!theirFollowers.contains(myUid)) {
          theirFollowers.add(myUid);
        }
      }

      tx.update(meRef, <String, dynamic>{'followingUids': myFollowing});
      tx.update(targetRef, <String, dynamic>{'followerUids': theirFollowers});

      return me.copyWith(followingUids: myFollowing);
    });
  }

  /// Loads profiles for [uids] (skips missing). Order matches [uids].
  Future<List<UserModel>> fetchUsersByIds(List<String> uids) async {
    final List<UserModel> result = <UserModel>[];
    for (final String uid in uids) {
      if (uid.isEmpty) {
        continue;
      }
      final UserModel? user = await fetch(uid);
      if (user != null) {
        result.add(user);
      }
    }
    return result;
  }

  /// Local-only starter. Not written until onboarding saves a unique username.
  UserModel defaultFor(User firebaseUser) {
    return UserModel(
      uid: firebaseUser.uid,
      username: '',
      email: firebaseUser.email ?? '',
      photoUrl: '',
      preferImperial: false,
      preferredCuisines: const <String>['Korean'],
    );
  }
}
