/// App user profile and preferences (PROJECT_SPEC §5-A).
class UserModel {
  UserModel({
    required this.uid,
    required this.username,
    required this.email,
    required this.photoUrl,
    this.preferImperial = false,
    this.preferredCuisines = const <String>['Korean'],
    this.equippedTitle,
    this.titleBadges = const <String>[],
    this.followingUids = const <String>[],
    this.followerUids = const <String>[],
    this.blockedUids = const <String>[],
    this.pendingRatingIds = const <String>[],
    this.cookCount = 0,
    this.fcmToken = '',
    this.pushMessages = false,
    this.pushFollows = false,
  });

  final String uid;

  /// Public handle shown on posts.
  final String username;
  final String email;
  final String photoUrl;

  /// When true, recipe amounts render as oz / cup.
  final bool preferImperial;

  final List<String> preferredCuisines;

  /// Currently equipped title badge shown on posts.
  final String? equippedTitle;

  /// Unlocked title badges the user can equip.
  final List<String> titleBadges;

  /// People this user follows.
  final List<String> followingUids;

  /// People who follow this user.
  final List<String> followerUids;

  /// Cooks this user has blocked (hidden from feeds, messages closed).
  final List<String> blockedUids;

  /// Recipe ids waiting for a post-cook rating (persisted on the account).
  final List<String> pendingRatingIds;

  /// Times the user finished Cooking Mode with a submitted rating.
  final int cookCount;

  /// Device FCM token (kept so profile saves do not wipe it).
  final String fcmToken;

  /// Opt-in: lock-screen push for new chat messages (default off).
  final bool pushMessages;

  /// Opt-in: lock-screen push for new followers (default off).
  final bool pushFollows;

  /// Single Settings toggle drives both message + follow pushes together.
  bool get pushAlertsEnabled => pushMessages || pushFollows;

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'username': username,
      'email': email,
      'photoUrl': photoUrl,
      'preferImperial': preferImperial,
      'preferredCuisines': preferredCuisines,
      'equippedTitle': equippedTitle,
      'titleBadges': titleBadges,
      'followingUids': followingUids,
      'followerUids': followerUids,
      'blockedUids': blockedUids,
      'pendingRatingIds': pendingRatingIds,
      'cookCount': cookCount,
      'fcmToken': fcmToken,
      'pushMessages': pushMessages,
      'pushFollows': pushFollows,
    };
  }

  factory UserModel.fromFirestore(String uid, Map<String, dynamic> data) {
    return UserModel(
      uid: uid,
      username: data['username'] as String? ?? '',
      email: data['email'] as String? ?? '',
      photoUrl: data['photoUrl'] as String? ?? '',
      preferImperial: data['preferImperial'] as bool? ?? false,
      preferredCuisines: (data['preferredCuisines'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>['Korean'],
      equippedTitle: data['equippedTitle'] as String?,
      titleBadges: (data['titleBadges'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      followingUids: (data['followingUids'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      followerUids: (data['followerUids'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      blockedUids: (data['blockedUids'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      pendingRatingIds: (data['pendingRatingIds'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      cookCount: (data['cookCount'] as num?)?.toInt() ?? 0,
      fcmToken: data['fcmToken'] as String? ?? '',
      pushMessages: data['pushMessages'] as bool? ?? false,
      pushFollows: data['pushFollows'] as bool? ?? false,
    );
  }

  UserModel copyWith({
    String? uid,
    String? username,
    String? email,
    String? photoUrl,
    bool? preferImperial,
    List<String>? preferredCuisines,
    String? equippedTitle,
    bool clearEquippedTitle = false,
    List<String>? titleBadges,
    List<String>? followingUids,
    List<String>? followerUids,
    List<String>? blockedUids,
    List<String>? pendingRatingIds,
    int? cookCount,
    String? fcmToken,
    bool? pushMessages,
    bool? pushFollows,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      preferImperial: preferImperial ?? this.preferImperial,
      preferredCuisines: preferredCuisines ?? this.preferredCuisines,
      equippedTitle: clearEquippedTitle
          ? null
          : (equippedTitle ?? this.equippedTitle),
      titleBadges: titleBadges ?? this.titleBadges,
      followingUids: followingUids ?? this.followingUids,
      followerUids: followerUids ?? this.followerUids,
      blockedUids: blockedUids ?? this.blockedUids,
      pendingRatingIds: pendingRatingIds ?? this.pendingRatingIds,
      cookCount: cookCount ?? this.cookCount,
      fcmToken: fcmToken ?? this.fcmToken,
      pushMessages: pushMessages ?? this.pushMessages,
      pushFollows: pushFollows ?? this.pushFollows,
    );
  }
}
