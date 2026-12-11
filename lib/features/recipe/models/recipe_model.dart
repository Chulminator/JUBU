import 'package:cloud_firestore/cloud_firestore.dart';

import 'dietary_flags.dart';
import 'recipe_photos.dart';

/// A single recipe ingredient with optional store aisle tip.
class Ingredient {
  Ingredient({
    required this.name,
    required this.amount,
    required this.unit,
    this.storeTip,
  });

  final String name;
  final double amount;
  final String unit;

  /// Optional aisle / store tip (e.g. Trader Joe's spice aisle).
  final String? storeTip;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'name': name,
        'amount': amount,
        'unit': unit,
        'storeTip': storeTip,
      };

  factory Ingredient.fromMap(Map<String, dynamic> map) {
    return Ingredient(
      name: map['name'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      unit: map['unit'] as String? ?? '',
      storeTip: map['storeTip'] as String?,
    );
  }
}

/// One cooking instruction, optionally with a timer and photo.
class RecipeStep {
  RecipeStep({
    required this.stepNumber,
    required this.instruction,
    this.timerMinutes,
    this.imagePath,
  });

  final int stepNumber;
  final String instruction;
  final int? timerMinutes;

  /// Local gallery file path or Storage URL for an optional step photo.
  final String? imagePath;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'stepNumber': stepNumber,
        'instruction': instruction,
        'timerMinutes': timerMinutes,
        'imagePath': imagePath,
      };

  factory RecipeStep.fromMap(Map<String, dynamic> map) {
    return RecipeStep(
      stepNumber: (map['stepNumber'] as num?)?.toInt() ?? 0,
      instruction: map['instruction'] as String? ?? '',
      timerMinutes: (map['timerMinutes'] as num?)?.toInt(),
      imagePath: map['imagePath'] as String?,
    );
  }
}

/// Recipe diary entry with cook measures (aligned with PROJECT_SPEC §5).
class RecipeModel {
  RecipeModel({
    required this.id,
    required this.title,
    required this.description,
    required this.authorId,
    required this.username,
    this.authorTitle,
    required this.imageUrl,
    this.prepTimeMinutes = 0,
    this.cookTimeMinutes = 0,
    int? cookingTimeMinutes,
    this.difficulty = RecipeDifficulty.medium,
    this.dietaryFlags = const DietaryFlags(),
    this.systemTags = const <String>[],
    required this.ingredients,
    required this.steps,
    this.satisfactionScore = 5.0,
    this.hashtags = const <String>['microwave only!'],
    this.cookNote,
    this.ratingComment,
    this.parentRecipeId,
    this.remixCount = 0,
    this.isPublic = true,
    this.servings = 2,
    required this.createdAt,
  }) : cookingTimeMinutes = cookingTimeMinutes ??
            ((prepTimeMinutes < 0 ? 0 : prepTimeMinutes) +
                (cookTimeMinutes < 0 ? 0 : cookTimeMinutes));

  final String id;
  final String title;
  final String description;
  final String authorId;

  /// Public handle shown on posts and profiles.
  final String username;
  final String? authorTitle;
  final String imageUrl;

  /// Hands-on prep / mise en place.
  final int prepTimeMinutes;

  /// Active cook / simmer / bake time.
  final int cookTimeMinutes;

  /// Total minutes (prep + cook). Kept for older clients / feed chips.
  final int cookingTimeMinutes;

  final RecipeDifficulty difficulty;
  final DietaryFlags dietaryFlags;

  /// Auto tags like `sys_nut_free` — not shown in the public hashtag line.
  final List<String> systemTags;

  final List<Ingredient> ingredients;
  final List<RecipeStep> steps;

  /// Community / cook satisfaction rating out of 5.0.
  double satisfactionScore;

  /// Hashtags shown as `#tag` text (no chip UI on the feed).
  final List<String> hashtags;

  /// Optional real-cook tip memo from the author.
  final String? cookNote;

  /// Optional short comment (~20 words) left when rating after cooking.
  String? ratingComment;

  final String? parentRecipeId;
  final int remixCount;

  /// Missing on older posts, which stay public. Forks start private.
  final bool isPublic;

  /// Base number of servings the ingredient amounts were written for.
  final int servings;

  final DateTime createdAt;

  /// Formats tags as `#foo #bar` (space between tags; no spaces inside a tag).
  String get hashtagsLine {
    return hashtags
        .map((String t) {
          final String clean = t
              .trim()
              .replaceFirst(RegExp(r'^#+'), '')
              .replaceAll(RegExp(r'\s+'), '');
          if (clean.isEmpty || clean.startsWith('sys_')) {
            return '';
          }
          return '#$clean';
        })
        .where((String s) => s.isNotEmpty)
        .join(' ');
  }

  /// Firestore field map. Document id is assigned by Firestore (`add`), not stored here.
  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'title': title,
      'description': description,
      'authorId': authorId,
      'username': username,
      'authorTitle': authorTitle,
      'imageUrl': imageUrl,
      'prepTimeMinutes': prepTimeMinutes,
      'cookTimeMinutes': cookTimeMinutes,
      'cookingTimeMinutes': cookingTimeMinutes,
      'difficulty': difficulty.firestoreValue,
      'dietaryFlags': dietaryFlags.toMap(),
      'systemTags': systemTags,
      'ingredients': ingredients.map((Ingredient e) => e.toMap()).toList(),
      'steps': steps.map((RecipeStep e) => e.toMap()).toList(),
      'satisfactionScore': satisfactionScore,
      'hashtags': hashtags,
      'cookNote': cookNote,
      'ratingComment': ratingComment,
      'parentRecipeId': parentRecipeId,
      'remixCount': remixCount,
      'isPublic': isPublic,
      'servings': servings,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory RecipeModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final created = data['createdAt'];
    final int legacyTotal =
        (data['cookingTimeMinutes'] as num?)?.toInt() ?? 0;
    final int prep = (data['prepTimeMinutes'] as num?)?.toInt() ?? 0;
    final int cook = (data['cookTimeMinutes'] as num?)?.toInt() ??
        (prep == 0 ? legacyTotal : 0);
    final DietaryFlags flags = DietaryFlags.fromMap(
      data['dietaryFlags'] is Map
          ? Map<String, dynamic>.from(data['dietaryFlags'] as Map)
          : null,
    );
    return RecipeModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      authorId: data['authorId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      authorTitle: data['authorTitle'] as String?,
      imageUrl: RecipePhotos.repair(data['imageUrl'] as String?, doc.id),
      prepTimeMinutes: prep,
      cookTimeMinutes: cook,
      cookingTimeMinutes: legacyTotal > 0 ? legacyTotal : prep + cook,
      difficulty: RecipeDifficultyX.fromFirestore(data['difficulty'] as String?),
      dietaryFlags: flags,
      systemTags: (data['systemTags'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          flags.toSystemTags(),
      ingredients: _maps(data['ingredients'])
          .map(Ingredient.fromMap)
          .toList(),
      steps: _maps(data['steps']).map(RecipeStep.fromMap).toList(),
      satisfactionScore: (data['satisfactionScore'] as num?)?.toDouble() ?? 5,
      hashtags: (data['hashtags'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
      cookNote: data['cookNote'] as String?,
      ratingComment: data['ratingComment'] as String?,
      parentRecipeId: data['parentRecipeId'] as String?,
      remixCount: (data['remixCount'] as num?)?.toInt() ?? 0,
      isPublic: data['isPublic'] as bool? ?? true,
      servings: (data['servings'] as num?)?.toInt() ?? 2,
      createdAt: created is Timestamp
          ? created.toDate()
          : DateTime.now(),
    );
  }

  static List<Map<String, dynamic>> _maps(Object? raw) {
    if (raw is! List) {
      return const <Map<String, dynamic>>[];
    }
    return raw
        .whereType<Map>()
        .map((Map e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
