import 'package:cloud_firestore/cloud_firestore.dart';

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

  /// Local gallery file path for an optional step photo.
  /// Stored as a string for now (not Firebase Storage).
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
    required this.category,
    required this.cookingTimeMinutes,
    required this.ingredients,
    required this.steps,
    this.satisfactionScore = 5.0,
    this.hashtags = const <String>['microwave only!'],
    this.cookNote,
    this.ratingComment,
    this.parentRecipeId,
    this.remixCount = 0,
    this.servings = 2,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String authorId;

  /// Public handle shown on posts and profiles.
  final String username;
  final String? authorTitle;
  final String imageUrl;
  final String category;
  final int cookingTimeMinutes;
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
          return clean.isEmpty ? '' : '#$clean';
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
      'category': category,
      'cookingTimeMinutes': cookingTimeMinutes,
      'ingredients': ingredients.map((Ingredient e) => e.toMap()).toList(),
      'steps': steps.map((RecipeStep e) => e.toMap()).toList(),
      'satisfactionScore': satisfactionScore,
      'hashtags': hashtags,
      'cookNote': cookNote,
      'ratingComment': ratingComment,
      'parentRecipeId': parentRecipeId,
      'remixCount': remixCount,
      'servings': servings,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory RecipeModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final created = data['createdAt'];
    return RecipeModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      authorId: data['authorId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      authorTitle: data['authorTitle'] as String?,
      imageUrl: data['imageUrl'] as String? ?? '',
      category: data['category'] as String? ?? '',
      cookingTimeMinutes: (data['cookingTimeMinutes'] as num?)?.toInt() ?? 0,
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
