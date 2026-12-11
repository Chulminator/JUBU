import 'package:flutter_test/flutter_test.dart';
import 'package:jubu/features/recipe/models/dietary_flags.dart';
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

  test('vegan preference moves a vegan recipe in front', () {
    final RecipeModel vegan = _recipe(
      id: 'vegan',
      createdAt: DateTime(2026, 1, 1),
      hashtags: const <String>['salad'],
      dietaryFlags: const DietaryFlags(),
    );
    final RecipeModel meat = _recipe(
      id: 'meat',
      createdAt: DateTime(2026, 8, 1),
      hashtags: const <String>['beef'],
      dietaryFlags: const DietaryFlags(vegan: false, vegetarian: false),
    );

    final List<RecipeModel> ranked = recommendRecipes(
      recipes: <RecipeModel>[meat, vegan],
      preferredCuisines: const <String>['Vegan'],
    );

    expect(ranked.first.id, 'vegan');
  });

  test('seafood-free leaves seafood behind even when the cuisine matches', () {
    final RecipeModel salmon = _recipe(
      id: 'salmon',
      createdAt: DateTime(2026, 1, 1),
      hashtags: const <String>['korean'],
      dietaryFlags: const DietaryFlags(vegan: false, vegetarian: false),
    );
    final RecipeModel tofu = _recipe(
      id: 'tofu',
      createdAt: DateTime(2026, 2, 1),
      hashtags: const <String>['korean'],
    );

    final List<RecipeModel> ranked = recommendRecipes(
      recipes: <RecipeModel>[salmon, tofu],
      preferredCuisines: const <String>['Korean', 'Seafood-free'],
    );

    expect(ranked.map((RecipeModel r) => r.id).toList(), <String>[
      'tofu',
      'salmon',
    ]);
  });

  test('nut-free moves a nut recipe to the back', () {
    final RecipeModel nuts = _recipe(
      id: 'nuts',
      createdAt: DateTime(2026, 1, 1),
      hashtags: const <String>['snack'],
      dietaryFlags: const DietaryFlags(nutFree: false),
    );
    final RecipeModel plain = _recipe(
      id: 'plain',
      createdAt: DateTime(2026, 2, 1),
      hashtags: const <String>['snack'],
    );

    final List<RecipeModel> ranked = recommendRecipes(
      recipes: <RecipeModel>[nuts, plain],
      preferredCuisines: const <String>['Nut-free'],
    );

    expect(ranked.map((RecipeModel r) => r.id).toList(), <String>[
      'plain',
      'nuts',
    ]);
  });
}

RecipeModel _recipe({
  required String id,
  required DateTime createdAt,
  required List<String> hashtags,
  List<Ingredient> ingredients = const <Ingredient>[],
  DietaryFlags dietaryFlags = const DietaryFlags(),
}) {
  return RecipeModel(
    id: id,
    title: id,
    description: 'desc',
    authorId: 'someone',
    username: 'cook',
    imageUrl: '',
    cookingTimeMinutes: 10,
    ingredients: ingredients,
    steps: const <RecipeStep>[],
    hashtags: hashtags,
    dietaryFlags: dietaryFlags,
    createdAt: createdAt,
  );
}
