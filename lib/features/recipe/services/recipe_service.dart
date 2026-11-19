import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/recipe_model.dart';
import 'mock_recipe_service.dart';

/// Firestore `recipes` collection. Falls back to [MockRecipeService] in the UI
/// when a stream fails.
class RecipeService {
  RecipeService._();

  static final RecipeService instance = RecipeService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _recipes =>
      _db.collection('recipes');

  /// Newest first. Explore uses the full list; Friends filters client-side.
  Stream<List<RecipeModel>> getRecipesStream() {
    return _recipes
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) => snap.docs
              .map(RecipeModel.fromFirestore)
              .toList(growable: false),
        );
  }

  Future<RecipeModel?> getRecipe(String id) async {
    final DocumentSnapshot<Map<String, dynamic>> snap =
        await _recipes.doc(id).get();
    if (!snap.exists) {
      return null;
    }
    return RecipeModel.fromFirestore(snap);
  }

  Future<List<RecipeModel>> getRecipesByIds(List<String> ids) async {
    final List<RecipeModel> result = <RecipeModel>[];
    for (final String id in ids) {
      final RecipeModel? recipe = await getRecipe(id);
      if (recipe != null) {
        result.add(recipe);
      }
    }
    return result;
  }

  /// Creates a remix under [uid] and bumps the parent's [remixCount].
  Future<void> remixRecipe({
    required RecipeModel source,
    required String uid,
    required String username,
    String? authorTitle,
  }) async {
    final RecipeModel remix = RecipeModel(
      id: 'local',
      title: '${source.title} (remix)',
      description: source.description,
      authorId: uid,
      username: username,
      authorTitle: authorTitle,
      imageUrl: source.imageUrl,
      category: source.category,
      cookingTimeMinutes: source.cookingTimeMinutes,
      ingredients: source.ingredients,
      steps: source.steps,
      satisfactionScore: 5.0,
      hashtags: source.hashtags,
      cookNote: source.cookNote,
      parentRecipeId: source.id,
      remixCount: 0,
      servings: source.servings,
      createdAt: DateTime.now(),
    );
    await _recipes.add(remix.toFirestore());
    await _recipes.doc(source.id).update(<String, dynamic>{
      'remixCount': FieldValue.increment(1),
    });
  }

  /// Auto-id document. Local [RecipeModel.id] is ignored.
  Future<void> addRecipe(RecipeModel recipe) async {
    await _recipes.add(recipe.toFirestore());
  }

  Future<void> updateRecipeRating(
    String recipeId,
    double rating,
    String? comment,
  ) async {
    final String? trimmed = comment?.trim();
    await _recipes.doc(recipeId).update(<String, dynamic>{
      'satisfactionScore': rating,
      'ratingComment': (trimmed == null || trimmed.isEmpty) ? null : trimmed,
    });
  }

  /// Posts whose `authorId` is the Firebase Auth uid. Sorted newest first
  /// on the client so a composite index is not required.
  Future<List<RecipeModel>> getMyRecipes(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _recipes.where('authorId', isEqualTo: uid).get();
    final List<RecipeModel> list =
        snap.docs.map(RecipeModel.fromFirestore).toList();
    list.sort(
      (RecipeModel a, RecipeModel b) => b.createdAt.compareTo(a.createdAt),
    );
    return list;
  }

  /// Uploads Mock samples once, with auto-ids, only when `recipes` is empty.
  /// Sample authors stay as other people (`current_user_me` is remapped).
  Future<void> seedInitialDataIfEmpty() async {
    final QuerySnapshot<Map<String, dynamic>> existing =
        await _recipes.limit(1).get();
    if (existing.docs.isNotEmpty) {
      return;
    }

    for (final RecipeModel recipe in MockRecipeService.getRecipes()) {
      final String authorId =
          recipe.authorId == MockRecipeService.currentUserId
              ? 'seed_user_chulmin'
              : recipe.authorId;
      final RecipeModel seeded = RecipeModel(
        id: recipe.id,
        title: recipe.title,
        description: recipe.description,
        authorId: authorId,
        username: recipe.username,
        authorTitle: recipe.authorTitle,
        imageUrl: recipe.imageUrl,
        category: recipe.category,
        cookingTimeMinutes: recipe.cookingTimeMinutes,
        ingredients: recipe.ingredients,
        steps: recipe.steps,
        satisfactionScore: recipe.satisfactionScore,
        hashtags: recipe.hashtags,
        cookNote: recipe.cookNote,
        ratingComment: recipe.ratingComment,
        parentRecipeId: recipe.parentRecipeId,
        remixCount: recipe.remixCount,
        servings: recipe.servings,
        createdAt: recipe.createdAt,
      );
      await _recipes.add(seeded.toFirestore());
    }
  }
}
