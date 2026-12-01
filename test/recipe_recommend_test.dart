import 'package:flutter_test/flutter_test.dart';
import 'package:jubu/features/recipe/models/recipe_model.dart';
import 'package:jubu/features/recipe/services/recipe_recommend.dart';

void main() {
  test('korea and korean count as close, korean and fusion do not', () {
    expect(jaroWinkler('korea', 'korean'), greaterThan(0.9));
    expect(jaroWinkler('korean', 'fusion'), lessThan(0.88));
  });

  test('home list puts a close hashtag ahead of a newer unrelated recipe', () {
    final RecipeModel olderKorean = _recipe(
      id: 'older',
      createdAt: DateTime(2026, 1, 1),
      hashtags: const <String>['korean'],
    );
    final RecipeModel newerOther = _recipe(
      id: 'newer',
      createdAt: DateTime(2026, 8, 1),
      hashtags: const <String>['fusion'],
    );

    final List<RecipeModel> ranked = recommendRecipes(
      recipes: <RecipeModel>[newerOther, olderKorean],
      preferredCuisines: const <String>['Korean'],
    );

    expect(ranked.map((RecipeModel r) => r.id).toList(), <String>[
      'older',
      'newer',
    ]);
  });
}

RecipeModel _recipe({
  required String id,
  required DateTime createdAt,
  required List<String> hashtags,
}) {
  return RecipeModel(
    id: id,
    title: id,
    description: 'desc',
    authorId: 'someone',
    username: 'cook',
    imageUrl: '',
    cookingTimeMinutes: 10,
    ingredients: const <Ingredient>[],
    steps: const <RecipeStep>[],
    hashtags: hashtags,
    createdAt: createdAt,
  );
}
