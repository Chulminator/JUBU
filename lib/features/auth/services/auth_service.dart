import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'user_service.dart';

/// Firebase Auth wrapper (Google + anonymous guest).
class AuthService extends ChangeNotifier {
  AuthService({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
  })  : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignInOverride = googleSignIn;

  static const String webClientId =
      '190539958945-3mlsuhrdgkh1qof78nrllo0ti74pcajj.apps.googleusercontent.com';

  static const int webDevPort = 7357;

  final FirebaseAuth _auth;
  final GoogleSignIn? _googleSignInOverride;
  GoogleSignIn? _googleSignInLazy;

  GoogleSignIn get _googleSignIn {
    final GoogleSignIn? override = _googleSignInOverride;
    if (override != null) {
      return override;
    }
    return _googleSignInLazy ??= GoogleSignIn(
      scopes: const <String>['email', 'profile'],
      serverClientId: webClientId,
    );
  }

  bool _needsOnboarding = false;

  bool get needsOnboarding => _needsOnboarding;

  User? get currentUser => _auth.currentUser;

  late final Stream<User?> authStateChanges = _auth.authStateChanges();

  void completeOnboarding() {
    if (!_needsOnboarding) {
      return;
    }
    _needsOnboarding = false;
    notifyListeners();
  }

  void requestOnboarding() {
    _needsOnboarding = true;
    notifyListeners();
  }

  /// [isSignUp] true → always go to profile setup.
  /// false (Sign in) → setup only when no Firestore profile / empty username.
  Future<UserCredential?> signInWithGoogle({
    required bool isSignUp,
  }) async {
    try {
      final UserCredential? userCredential = kIsWeb
          ? await _signInWithGoogleWeb()
          : await _signInWithGoogleMobile();
      if (userCredential?.user == null) {
        return null;
      }

      final String uid = userCredential!.user!.uid;
      final existing = await UserService.instance.fetch(uid);
      final bool missingProfile = existing == null ||
          existing.username.trim().isEmpty;

      if (isSignUp) {
        _needsOnboarding = true;
      } else {
        // Sign in without an account → same setup flow as Sign up.
        _needsOnboarding = missingProfile;
      }
      notifyListeners();
      return userCredential;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  Future<UserCredential> _signInWithGoogleWeb() async {
    final GoogleAuthProvider provider = GoogleAuthProvider();
    provider.addScope('email');
    provider.addScope('profile');
    return _auth.signInWithPopup(provider);
  }

  Future<UserCredential?> _signInWithGoogleMobile() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      return null;
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    return _auth.signInWithCredential(credential);
  }

  Future<UserCredential> signInAnonymously() async {
    final UserCredential userCredential = await _auth.signInAnonymously();
    _needsOnboarding = true;
    notifyListeners();
    return userCredential;
  }

  Future<void> signOut() async {
    _needsOnboarding = false;
    if (!kIsWeb) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
    notifyListeners();
  }

  /// Call from a button press (keeps web Google popup ungated).
  Future<void> reauthenticateForDeactivate() async {
    final User? user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      return;
    }
    await _reauthenticate(user);
  }

  /// Deletes Firestore profile + Auth user, then signs out.
  ///
  /// Call [reauthenticateForDeactivate] from the confirm button first
  /// (especially on web), then this method — avoids a second Google prompt.
  Future<void> deactivateAccount({
    required Future<void> Function() deleteProfile,
  }) async {
    User? user = _auth.currentUser;
    if (user == null) {
      return;
    }

    await deleteProfile();

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        await _reauthenticate(user);
        user = _auth.currentUser;
        if (user == null) {
          throw FirebaseAuthException(
            code: 'user-not-found',
            message: 'Signed out during reauthentication',
          );
        }
        await user.delete();
      } else {
        rethrow;
      }
    }

    await _clearLocalSession();
  }

  Future<void> _reauthenticate(User user) async {
    final bool isGoogle = user.providerData
        .any((UserInfo p) => p.providerId == 'google.com');
    if (!isGoogle) {
      return;
    }

    if (kIsWeb) {
      final GoogleAuthProvider provider = GoogleAuthProvider();
      provider.addScope('email');
      provider.addScope('profile');
      await user.reauthenticateWithPopup(provider);
      return;
    }

    // Force a fresh Google token (cached silent sign-in is not "recent").
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }

    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      throw FirebaseAuthException(
        code: 'user-cancelled',
        message: 'Reauthentication cancelled',
      );
    }
    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    if (googleAuth.idToken == null && googleAuth.accessToken == null) {
      throw FirebaseAuthException(
        code: 'missing-google-token',
        message: 'Google did not return a token. Try Sign in again first.',
      );
    }
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    await user.reauthenticateWithCredential(credential);
  }

  Future<void> _clearLocalSession() async {
    _needsOnboarding = false;
    if (!kIsWeb) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    try {
      if (_auth.currentUser != null) {
        await _auth.signOut();
      }
    } catch (_) {}
    notifyListeners();
  }
}
