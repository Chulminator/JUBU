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
