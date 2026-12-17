import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/dietary_flags.dart';
import '../models/recipe_comment.dart';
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

  /// How long a deleted account's recipes stay private before purge.
  static const Duration accountRecipeRetention = Duration(days: 30);

  /// Public recipes, newest first. Private posts are not in this query.
  /// Sorted on the client so the feed does not need a composite index.
  Stream<List<RecipeModel>> getRecipesStream() {
    return _recipes.where('isPublic', isEqualTo: true).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<RecipeModel> list = snap.docs
            .map(RecipeModel.fromFirestore)
            .toList(growable: true);
        list.sort(
          (RecipeModel a, RecipeModel b) => b.createdAt.compareTo(a.createdAt),
        );
        return list;
      },
    );
  }

  Future<RecipeModel?> getRecipe(String id) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _recipes.doc(id).get();
      if (!snap.exists) {
        return null;
      }
      return RecipeModel.fromFirestore(snap);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return null;
      }
      rethrow;
    }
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

  CollectionReference<Map<String, dynamic>> _comments(String recipeId) =>
      _recipes.doc(recipeId).collection('comments');

  /// Oldest first. A missing [createdAt] (server timestamp still pending) stays last.
  Stream<List<RecipeComment>> watchComments(String recipeId) {
    return _comments(recipeId).orderBy('createdAt').snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<RecipeComment> list =
            snap.docs.map(RecipeComment.fromFirestore).toList();
        list.sort((RecipeComment a, RecipeComment b) {
          final DateTime? at = a.createdAt;
          final DateTime? bt = b.createdAt;
          if (at == null && bt == null) {
            return 0;
          }
          if (at == null) {
            return 1;
          }
          if (bt == null) {
            return -1;
          }
          return at.compareTo(bt);
        });
        return list;
      },
    );
  }

  Future<void> addComment({
    required String recipeId,
    required String authorId,
    required String username,
    required String text,
    String? parentId,
  }) async {
    final String body = text.trim();
    final String parent = parentId?.trim() ?? '';
    if (recipeId.isEmpty || authorId.isEmpty || body.isEmpty) {
      return;
    }
    final Map<String, dynamic> data = <String, dynamic>{
      'authorId': authorId,
      'username': username.trim(),
      'text': body,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (parent.isNotEmpty) {
      data['parentId'] = parent;
    }
    await _comments(recipeId).add(data);
  }

  /// Deletes [commentId]. [replyIds] are removed first so a thread can go with its parent.
  Future<void> deleteComment(
    String recipeId,
    String commentId, {
    List<String> replyIds = const <String>[],
  }) async {
    if (recipeId.isEmpty || commentId.isEmpty) {
      return;
    }
    for (final String replyId in replyIds) {
      if (replyId.isEmpty || replyId == commentId) {
        continue;
      }
      await _comments(recipeId).doc(replyId).delete();
    }
    await _comments(recipeId).doc(commentId).delete();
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

  /// Public forks of [parentId], newest first. Private forks stay out.
  Future<List<RecipeModel>> getPublicForks(String parentId) async {
    final String id = parentId.trim();
    if (id.isEmpty) {
      return const <RecipeModel>[];
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await _recipes
        .where('parentRecipeId', isEqualTo: id)
        .where('isPublic', isEqualTo: true)
        .get();
    final List<RecipeModel> list =
        snap.docs.map(RecipeModel.fromFirestore).toList();
    list.sort(
      (RecipeModel a, RecipeModel b) => b.createdAt.compareTo(a.createdAt),
    );
    return list;
  }

  /// Posts by [uid]. [publicOnly] is required when [uid] is someone else,
  /// so a private recipe does not fail the whole query.
  Future<List<RecipeModel>> getMyRecipes(
    String uid, {
    bool publicOnly = false,
  }) async {
    Query<Map<String, dynamic>> query =
        _recipes.where('authorId', isEqualTo: uid);
    if (publicOnly) {
      query = query.where('isPublic', isEqualTo: true);
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await query.get();
    final List<RecipeModel> list =
        snap.docs.map(RecipeModel.fromFirestore).toList();
    list.sort(
      (RecipeModel a, RecipeModel b) => b.createdAt.compareTo(a.createdAt),
    );
    return list;
  }

  /// Account deletion: every recipe by [authorId] becomes private and is
  /// marked for deletion after [accountRecipeRetention].
  Future<void> scheduleAuthorRecipesForDeletion(String authorId) async {
    if (authorId.isEmpty) {
      return;
    }
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _recipes.where('authorId', isEqualTo: authorId).get();
    if (snap.docs.isEmpty) {
      return;
    }
    final Timestamp purgeAt = Timestamp.fromDate(
      DateTime.now().toUtc().add(accountRecipeRetention),
    );
    const int chunk = 400;
    for (int i = 0; i < snap.docs.length; i += chunk) {
      final int end =
          i + chunk > snap.docs.length ? snap.docs.length : i + chunk;
      final WriteBatch batch = _db.batch();
      for (int j = i; j < end; j++) {
        batch.update(snap.docs[j].reference, <String, dynamic>{
          'isPublic': false,
          'purgeAt': purgeAt,
        });
      }
      await batch.commit();
    }
  }

  /// Writes [username] onto every recipe by [authorId] that still has another name.
  Future<void> renameAuthorOnRecipes(String authorId, String username) async {
    final String uid = authorId.trim();
    final String handle = username.trim();
    if (uid.isEmpty || handle.isEmpty) {
      return;
    }
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _recipes.where('authorId', isEqualTo: uid).get();
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> stale = snap.docs
        .where(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              (doc.data()['username'] as String? ?? '') != handle,
        )
        .toList(growable: false);
    const int chunk = 400;
    for (int i = 0; i < stale.length; i += chunk) {
      final int end = i + chunk > stale.length ? stale.length : i + chunk;
      final WriteBatch batch = _db.batch();
      for (int j = i; j < end; j++) {
        batch.update(stale[j].reference, <String, dynamic>{
          'username': handle,
        });
      }
      await batch.commit();
    }
  }

  RecipeModel _seedModel(RecipeModel recipe) {
    final String authorId =
        recipe.authorId == MockRecipeService.currentUserId
            ? 'seed_user_chulmin'
            : recipe.authorId;
    return RecipeModel(
      id: 'seed_${recipe.id}',
      title: recipe.title,
      description: recipe.description,
      authorId: authorId,
      username: recipe.username,
      authorTitle: recipe.authorTitle,
      imageUrl: recipe.imageUrl,
      prepTimeMinutes: recipe.prepTimeMinutes,
      cookTimeMinutes: recipe.cookTimeMinutes,
      cookingTimeMinutes: recipe.cookingTimeMinutes,
      difficulty: recipe.difficulty,
      dietaryFlags: recipe.dietaryFlags,
      systemTags: recipe.dietaryFlags.toSystemTags(),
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
  }

  /// Local seed catalog with Firestore `seed_*` ids (for upsert + UI fallback).
  List<RecipeModel> localSeedCatalog() {
    return MockRecipeService.getRecipes()
        .map(_seedModel)
        .toList(growable: false);
  }

  /// If remote is missing seed posts, append local catalog copies so Explore
  /// is not stuck on the old 6-sample set while uploads finish.
  List<RecipeModel> mergeWithLocalSeeds(List<RecipeModel> remote) {
    final Set<String> ids = remote.map((RecipeModel r) => r.id).toSet();
    final List<RecipeModel> extras = localSeedCatalog()
        .where((RecipeModel r) => !ids.contains(r.id))
        .toList(growable: false);
    if (extras.isEmpty) {
      return remote;
    }
    return <RecipeModel>[...remote, ...extras];
  }

  /// Upserts all mock `seed_*` docs in batches. Safe to call every launch.
  Future<int> seedInitialDataIfEmpty() async {
    final List<RecipeModel> catalog = localSeedCatalog();
    int written = 0;
    const int chunk = 400;
    for (int i = 0; i < catalog.length; i += chunk) {
      final int end =
          i + chunk > catalog.length ? catalog.length : i + chunk;
      final WriteBatch batch = _db.batch();
      for (int j = i; j < end; j++) {
        final RecipeModel model = catalog[j];
        batch.set(
          _recipes.doc(model.id),
          model.toFirestore(),
          SetOptions(merge: true),
        );
        written++;
      }
      await batch.commit();
    }
    return written;
  }

  /// Backfills prep/cook/difficulty/dietary on existing seed_* docs (dummy data).
  Future<void> patchSeedMetadata() async {
    for (final RecipeModel recipe in MockRecipeService.getRecipes()) {
      final String docId = 'seed_${recipe.id}';
      final DocumentReference<Map<String, dynamic>> ref = _recipes.doc(docId);
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
      if (!snap.exists) {
        await ref.set(_seedModel(recipe).toFirestore());
        continue;
      }
      final Map<String, dynamic> data = snap.data() ?? <String, dynamic>{};
      final Map<String, dynamic> patch = <String, dynamic>{
        'prepTimeMinutes': recipe.prepTimeMinutes,
        'cookTimeMinutes': recipe.cookTimeMinutes,
        'cookingTimeMinutes': recipe.cookingTimeMinutes,
        'difficulty': recipe.difficulty.firestoreValue,
        'dietaryFlags': recipe.dietaryFlags.toMap(),
        'systemTags': recipe.dietaryFlags.toSystemTags(),
      };
      final bool needsPatch = data['difficulty'] == null ||
          data['prepTimeMinutes'] == null ||
          data['cookTimeMinutes'] == null ||
          data['dietaryFlags'] == null ||
          data['prepTimeMinutes'] != recipe.prepTimeMinutes ||
          data['cookTimeMinutes'] != recipe.cookTimeMinutes ||
          data['difficulty'] != recipe.difficulty.firestoreValue;
      if (needsPatch) {
        await ref.update(patch);
      }
    }
  }

  /// Removes extra copies of the three sample posts (same title + seed author).
  /// Keeps a `seed_*` doc when present, otherwise the oldest.
  Future<int> cleanupDuplicateSeedPosts() async {
    final Set<String> seedTitles = MockRecipeService.getRecipes()
        .map((RecipeModel r) => r.title)
        .toSet();
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _recipes.where('isPublic', isEqualTo: true).get();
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
