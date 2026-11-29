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

  static const Set<String> _seedAuthorIds = <String>{
    'seed_user_chulmin',
    'user_emily',
    'user_alex',
  };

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

  /// Auto-id document. Local [RecipeModel.id] is ignored.
  Future<void> addRecipe(RecipeModel recipe) async {
    await _recipes.add(recipe.toFirestore());
  }

  /// Creates a new post; when [parentRecipeId] is set, bumps that parent's
  /// [remixCount] (inspired-by / cook-your-version).
  Future<void> addRecipeInspired(RecipeModel recipe) async {
    await _recipes.add(recipe.toFirestore());
    final String? parentId = recipe.parentRecipeId;
    if (parentId == null || parentId.isEmpty) {
      return;
    }
    try {
      await _recipes.doc(parentId).update(<String, dynamic>{
        'remixCount': FieldValue.increment(1),
      });
    } catch (_) {}
  }

  /// Full replace of recipe fields (author-only via rules).
  Future<void> updateRecipe(RecipeModel recipe) async {
    await _recipes.doc(recipe.id).set(recipe.toFirestore());
  }

  /// Author-only (enforced by Firestore rules).
  Future<void> deleteRecipe(String recipeId) async {
    await _recipes.doc(recipeId).delete();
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

  /// Uploads Mock samples once with **fixed** doc ids so re-runs never
  /// duplicate. Sample authors stay as other people.
  Future<void> seedInitialDataIfEmpty() async {
    for (final RecipeModel recipe in MockRecipeService.getRecipes()) {
      final String docId = 'seed_${recipe.id}';
      final DocumentReference<Map<String, dynamic>> ref = _recipes.doc(docId);
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
      if (snap.exists) {
        continue;
      }
      final String authorId =
          recipe.authorId == MockRecipeService.currentUserId
              ? 'seed_user_chulmin'
              : recipe.authorId;
      final RecipeModel seeded = RecipeModel(
        id: docId,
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
      await ref.set(seeded.toFirestore());
    }
  }

  /// Removes extra copies of the three sample posts (same title + seed author).
  /// Keeps a `seed_*` doc when present, otherwise the oldest.
  Future<int> cleanupDuplicateSeedPosts() async {
    final Set<String> seedTitles = MockRecipeService.getRecipes()
        .map((RecipeModel r) => r.title)
        .toSet();
    final QuerySnapshot<Map<String, dynamic>> snap = await _recipes.get();
    final Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>
        groups =
        <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};

    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, dynamic> data = doc.data();
      final String authorId = data['authorId'] as String? ?? '';
      final String title = data['title'] as String? ?? '';
      if (!_seedAuthorIds.contains(authorId) || !seedTitles.contains(title)) {
        continue;
      }
      final String key = '$authorId|$title';
      groups
          .putIfAbsent(
            key,
            () => <QueryDocumentSnapshot<Map<String, dynamic>>>[],
          )
          .add(doc);
    }

    int deleted = 0;
    for (final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs
        in groups.values) {
      if (docs.length <= 1) {
        continue;
      }
      docs.sort((
        QueryDocumentSnapshot<Map<String, dynamic>> a,
        QueryDocumentSnapshot<Map<String, dynamic>> b,
      ) {
        final int aSeed = a.id.startsWith('seed_') ? 0 : 1;
        final int bSeed = b.id.startsWith('seed_') ? 0 : 1;
        if (aSeed != bSeed) {
          return aSeed.compareTo(bSeed);
        }
        final Timestamp? at = a.data()['createdAt'] as Timestamp?;
        final Timestamp? bt = b.data()['createdAt'] as Timestamp?;
        if (at == null || bt == null) {
          return a.id.compareTo(b.id);
        }
        return at.compareTo(bt);
      });
      for (int i = 1; i < docs.length; i++) {
        await docs[i].reference.delete();
        deleted++;
      }
    }
    return deleted;
  }
}
