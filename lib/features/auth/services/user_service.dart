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
          releaseOld ? _usernameDoc(previousHandle) : null;

      // All reads before any writes.
      final DocumentReference<Map<String, dynamic>> userRef =
          _userDoc(user.uid);
      final DocumentSnapshot<Map<String, dynamic>> claim =
          await tx.get(claimRef);
      final DocumentSnapshot<Map<String, dynamic>> userSnap =
          await tx.get(userRef);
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

      // Follow lists are written by follow/block, not by profile saves.
      // A stale in-memory list must not wipe a count that just changed.
      final Map<String, dynamic> payload =
          user.copyWith(username: handle).toFirestore();
      final Map<String, dynamic>? existing = userSnap.data();
      if (userSnap.exists && existing != null) {
        if (existing.containsKey('followerUids')) {
          payload['followerUids'] = existing['followerUids'];
        }
        if (existing.containsKey('followingUids')) {
          payload['followingUids'] = existing['followingUids'];
        }
      }
      tx.set(userRef, payload);
    });
  }

  /// Live profile. Cache snapshots are skipped so an older local copy
  /// cannot put a follow count back.
  Stream<UserModel?> watch(String uid) {
    return _userDoc(uid).snapshots().where((DocumentSnapshot<Map<String, dynamic>> snap) {
      return !snap.metadata.isFromCache;
    }).map((DocumentSnapshot<Map<String, dynamic>> snap) {
      final Map<String, dynamic>? data = snap.data();
      if (!snap.exists || data == null) {
        return null;
      }
      return UserModel.fromFirestore(uid, data);
    });
  }

  /// Drops every follow link between [myUid] and [targetUid].
  /// Used when blocking. Unblock does not put the follow back.
  Future<UserModel> clearFollowLinksForBlock({
    required String myUid,
    required String targetUid,
  }) async {
    if (myUid.isEmpty || targetUid.isEmpty || myUid == targetUid) {
      throw StateError('Invalid block');
    }
    final DocumentSnapshot<Map<String, dynamic>> meSnap =
        await _userDoc(myUid).get();
    if (!meSnap.exists || meSnap.data() == null) {
      throw StateError('Your profile is missing');
    }
    final UserModel me = UserModel.fromFirestore(myUid, meSnap.data()!);
    final List<String> myFollowing = List<String>.from(me.followingUids)
      ..remove(targetUid);
    final List<String> myFollowers = List<String>.from(me.followerUids)
      ..remove(targetUid);
    if (myFollowing.length != me.followingUids.length ||
        myFollowers.length != me.followerUids.length) {
      await _userDoc(myUid).update(<String, dynamic>{
        'followingUids': myFollowing,
        'followerUids': myFollowers,
      });
    }

    final DocumentSnapshot<Map<String, dynamic>> targetSnap =
        await _userDoc(targetUid).get();
    final Map<String, dynamic>? targetData = targetSnap.data();
    if (targetSnap.exists && targetData != null) {
      final UserModel target =
          UserModel.fromFirestore(targetUid, targetData);
      if (target.followerUids.contains(myUid)) {
        try {
          await _userDoc(targetUid).update(<String, dynamic>{
            'followerUids': target.followerUids
                .where((String id) => id != myUid)
                .toList(),
          });
        } catch (_) {}
      }
      if (target.followingUids.contains(myUid)) {
        try {
          await _userDoc(targetUid).update(<String, dynamic>{
            'followingUids': target.followingUids
                .where((String id) => id != myUid)
                .toList(),
          });
        } catch (_) {}
      }
    }

    return me.copyWith(
      followingUids: myFollowing,
      followerUids: myFollowers,
    );
  }

  /// Removes profile + username claim. Does not delete Auth user.
  /// Username delete is best-effort so a missing `usernames` rule cannot
  /// block account deactivation.
  ///
  /// Also drops this uid from people they follow, so those follower counts
  /// do not keep a deleted account.
  Future<void> deleteProfile(UserModel user) async {
    for (final String uid in user.followingUids) {
      if (uid.isEmpty || uid == user.uid) {
        continue;
      }
      try {
        await _userDoc(uid).update(<String, dynamic>{
          'followerUids': FieldValue.arrayRemove(<String>[user.uid]),
        });
      } catch (_) {}
    }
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

      // Touch only the list that actually changes. A one-sided leftover
      // used to fail the whole unfollow, so the button stayed on Following.
      if (!_sameIdList(me.followingUids, myFollowing)) {
        tx.update(meRef, <String, dynamic>{'followingUids': myFollowing});
      }
      if (!_sameIdList(target.followerUids, theirFollowers)) {
        tx.update(targetRef, <String, dynamic>{'followerUids': theirFollowers});
      }

      return me.copyWith(followingUids: myFollowing);
    });
  }

  /// A follow counts only when both lists agree. Drops a one-sided leftover.
  Future<UserModel?> alignFollowLink({
    required String myUid,
    required String targetUid,
  }) async {
    if (myUid.isEmpty || targetUid.isEmpty || myUid == targetUid) {
      return null;
    }
    final UserModel? me = await fetch(myUid);
    final UserModel? target = await fetch(targetUid);
    if (me == null || target == null) {
      return me;
    }
    final List<String> following = List<String>.from(me.followingUids);
    final List<String> followers = List<String>.from(me.followerUids);
    bool changed = false;

    final bool iFollow = following.contains(targetUid);
    final bool listedAsFollower = target.followerUids.contains(myUid);
    if (iFollow != listedAsFollower) {
      if (iFollow) {
        following.remove(targetUid);
        changed = true;
      }
      if (listedAsFollower) {
        try {
          await _userDoc(targetUid).update(<String, dynamic>{
            'followerUids': target.followerUids
                .where((String id) => id != myUid)
                .toList(),
          });
        } catch (_) {}
      }
    }

    final bool theyFollow = followers.contains(targetUid);
    final bool listedAsFollowing = target.followingUids.contains(myUid);
    if (theyFollow != listedAsFollowing) {
      if (theyFollow) {
        followers.remove(targetUid);
        changed = true;
      }
      if (listedAsFollowing) {
        try {
          await _userDoc(targetUid).update(<String, dynamic>{
            'followingUids': target.followingUids
                .where((String id) => id != myUid)
                .toList(),
          });
        } catch (_) {}
      }
    }

    if (!changed) {
      return me;
    }
    await _userDoc(myUid).update(<String, dynamic>{
      'followingUids': following,
      'followerUids': followers,
    });
    return me.copyWith(
      followingUids: following,
      followerUids: followers,
    );
  }

  /// Drops follow ids whose profile was deleted, and saves the shorter lists.
  Future<UserModel> pruneMissingConnections(UserModel me) async {
    if (me.uid.isEmpty) {
      return me;
    }
    if (me.followingUids.isEmpty && me.followerUids.isEmpty) {
      return me;
    }
    final List<UserModel> followers =
        await fetchUsersByIds(me.followerUids);
    final List<UserModel> following =
        await fetchUsersByIds(me.followingUids);
    final Set<String> followerOk = followers
        .where((UserModel user) => user.followingUids.contains(me.uid))
        .map((UserModel user) => user.uid)
        .toSet();
    final Set<String> followingOk = following
        .where((UserModel user) => user.followerUids.contains(me.uid))
        .map((UserModel user) => user.uid)
        .toSet();
    final List<String> followerIds =
        me.followerUids.where(followerOk.contains).toList();
    final List<String> followingIds =
        me.followingUids.where(followingOk.contains).toList();
    final bool sameFollowers =
        _sameIdList(me.followerUids, followerIds);
    final bool sameFollowing =
        _sameIdList(me.followingUids, followingIds);
    if (sameFollowers && sameFollowing) {
      return me;
    }
    await _userDoc(me.uid).update(<String, dynamic>{
      'followerUids': followerIds,
      'followingUids': followingIds,
    });
    return me.copyWith(
      followerUids: followerIds,
      followingUids: followingIds,
    );
  }

  bool _sameIdList(List<String> a, List<String> b) {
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

  /// Prefix match on `usernames` doc ids (lowercase handles).
  Future<List<UserModel>> searchByUsernamePrefix(String raw) async {
    final String prefix =
        raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    if (prefix.isEmpty) {
      return const <UserModel>[];
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection('usernames')
        .orderBy(FieldPath.documentId)
        .startAt(<String>[prefix])
        .endAt(<String>['$prefix\uf8ff'])
        .limit(15)
        .get();
    final List<String> uids = snap.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
            doc.data()['uid'] as String? ?? '')
        .where((String uid) => uid.isNotEmpty)
        .toList();
    return fetchUsersByIds(uids);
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
