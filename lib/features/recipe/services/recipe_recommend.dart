import 'dart:math';

import '../models/recipe_model.dart';

/// Friends (home) tab: roughly half following / half discovery, **no fixed order**.
///
/// Each next card is picked at random from whichever pools still have items
/// (equal chance when both are non-empty). Refresh reshuffles. Discovery
/// ranking itself is still a placeholder (PROJECT_SPEC §7).
List<RecipeModel> buildFriendsHomeFeed({
  required List<RecipeModel> recipes,
  required List<String> followingUids,
  required List<String> preferredCuisines,
  Set<String> blockedUids = const <String>{},
  Random? random,
}) {
  final Random rng = random ?? Random();
  final Set<String> following = followingUids.toSet();
  final List<RecipeModel> visible = recipes
      .where((RecipeModel r) => !blockedUids.contains(r.authorId))
      .toList(growable: false);

  final List<RecipeModel> followQueue = visible
      .where((RecipeModel r) => following.contains(r.authorId))
      .toList()
    ..shuffle(rng);

  final List<RecipeModel> discoverQueue = recommendRecipes(
    recipes: visible
        .where((RecipeModel r) => !following.contains(r.authorId))
        .toList(growable: false),
    preferredCuisines: preferredCuisines,
  )..shuffle(rng);

  final List<RecipeModel> mixed = <RecipeModel>[];
  int fi = 0;
  int di = 0;
  while (fi < followQueue.length || di < discoverQueue.length) {
    final bool hasFollow = fi < followQueue.length;
    final bool hasDiscover = di < discoverQueue.length;
    if (hasFollow && hasDiscover) {
      if (rng.nextBool()) {
        mixed.add(followQueue[fi++]);
      } else {
        mixed.add(discoverQueue[di++]);
      }
    } else if (hasFollow) {
      mixed.add(followQueue[fi++]);
    } else {
      mixed.add(discoverQueue[di++]);
    }
  }
  return mixed;
}

/// Discovery ranking: preferred cuisine names against recipe hashtags.
///
/// Close spellings count (`korea` and `korean`). Recipes with no close tag
/// stay in the list, after the matches, newest first.
/// Placeholder — full personalization is PROJECT_SPEC §7.
List<RecipeModel> recommendRecipes({
  required List<RecipeModel> recipes,
  required List<String> preferredCuisines,
}) {
  final List<String> cuisines = _cuisineProbes(preferredCuisines);
  final List<RecipeModel> ranked = List<RecipeModel>.of(recipes);
  ranked.sort((RecipeModel a, RecipeModel b) {
    final double scoreA = _recipeScore(a, cuisines);
    final double scoreB = _recipeScore(b, cuisines);
    final int byScore = scoreB.compareTo(scoreA);
    if (byScore != 0) {
      return byScore;
    }
    return b.createdAt.compareTo(a.createdAt);
  });
  return ranked;
}

/// Jaro–Winkler similarity in 0..1. Identical strings are 1.
double jaroWinkler(String a, String b) {
  if (a == b) {
    return a.isEmpty ? 0 : 1;
  }
  if (a.isEmpty || b.isEmpty) {
    return 0;
  }
  final double jaro = _jaro(a, b);
  final int prefix = _commonPrefix(a, b, 4);
  return jaro + prefix * 0.1 * (1 - jaro);
}

const double _matchFloor = 0.88;

List<String> _cuisineProbes(List<String> preferredCuisines) {
  final List<String> probes = <String>[];
  for (final String raw in preferredCuisines) {
    final String whole = _token(raw);
    if (whole.length >= 3) {
      probes.add(whole);
    }
    for (final String word in raw.split(RegExp(r'\s+'))) {
      final String token = _token(word);
      if (token.length >= 3 && token != whole) {
        probes.add(token);
      }
    }
  }
  return probes;
}

double _recipeScore(RecipeModel recipe, List<String> cuisines) {
  if (cuisines.isEmpty) {
    return 0;
  }
  final List<String> tags = recipe.hashtags
      .map(_token)
      .where((String tag) => tag.length >= 3)
      .toList(growable: false);
  if (tags.isEmpty) {
    return 0;
  }
  double best = 0;
  for (final String cuisine in cuisines) {
    for (final String tag in tags) {
      final double score = jaroWinkler(cuisine, tag);
      if (score > best) {
        best = score;
      }
    }
  }
  if (best < _matchFloor) {
    return 0;
  }
  return best;
}

String _token(String raw) {
  return raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}

double _jaro(String a, String b) {
  final int aLen = a.length;
  final int bLen = b.length;
  final int window = (aLen > bLen ? aLen : bLen) ~/ 2 - 1;
  final int matchDistance = window < 0 ? 0 : window;
  final List<bool> aMatches = List<bool>.filled(aLen, false);
  final List<bool> bMatches = List<bool>.filled(bLen, false);
  var matches = 0;

  for (var i = 0; i < aLen; i++) {
    final int start = i - matchDistance < 0 ? 0 : i - matchDistance;
    final int end = i + matchDistance + 1 > bLen ? bLen : i + matchDistance + 1;
    for (var j = start; j < end; j++) {
      if (bMatches[j] || a[i] != b[j]) {
        continue;
      }
      aMatches[i] = true;
      bMatches[j] = true;
      matches++;
      break;
    }
  }
  if (matches == 0) {
    return 0;
  }

  var transpositions = 0;
  var k = 0;
  for (var i = 0; i < aLen; i++) {
    if (!aMatches[i]) {
      continue;
    }
    while (!bMatches[k]) {
      k++;
    }
    if (a[i] != b[k]) {
      transpositions++;
    }
    k++;
  }

  final double m = matches.toDouble();
  return (m / aLen + m / bLen + (m - transpositions / 2) / m) / 3;
}

int _commonPrefix(String a, String b, int max) {
  final int limit = a.length < b.length ? a.length : b.length;
  final int cap = limit < max ? limit : max;
  var count = 0;
  while (count < cap && a[count] == b[count]) {
    count++;
  }
  return count;
}
