import '../models/dietary_flags.dart';
import '../models/recipe_model.dart';

/// In-memory sample recipes and pending rating queue (pre-Firebase).
class MockRecipeService {
  MockRecipeService._();

  /// Mock uid for the signed-in user (My Log tests).
  static const String currentUserId = 'current_user_me';

  static final List<String> _pendingRatingIds = <String>[];
  static final Set<String> _ratedRecipeIds = <String>{};

  /// Recipes queued from Firestore (not in the hard-coded list).
  static final Map<String, RecipeModel> _pendingSnapshots = <String, RecipeModel>{};

  /// Returns all hard-coded recipes. No network or Firebase calls.
  static List<RecipeModel> getRecipes() =>
      List<RecipeModel>.unmodifiable(_recipes);

  /// Recipes written by the current mock user (My Log / diary).
  static List<RecipeModel> getMyRecipes() => List<RecipeModel>.unmodifiable(
        _recipes.where((RecipeModel r) => r.authorId == currentUserId),
      );

  static bool isPendingRating(String recipeId) =>
      _pendingRatingIds.contains(recipeId);

  static bool hasRated(String recipeId) => _ratedRecipeIds.contains(recipeId);

  /// Recipes waiting for the cooker's star rating after Cooking Mode.
  static List<RecipeModel> getPendingRatings() {
    final result = <RecipeModel>[];
    for (final id in _pendingRatingIds) {
      final RecipeModel? known = findById(id) ?? _pendingSnapshots[id];
      if (known != null) {
        result.add(known);
      }
    }
    return List<RecipeModel>.unmodifiable(result);
  }

  /// Queues a recipe for rating after cooking finishes.
  /// Local queue only — the rating itself is saved in Firestore.
  static void addPendingRating(String recipeId, {RecipeModel? recipe}) {
    if (recipe != null) {
      _pendingSnapshots[recipeId] = recipe;
    }
    if (_ratedRecipeIds.contains(recipeId)) {
      return;
    }
    if (!_pendingRatingIds.contains(recipeId)) {
      _pendingRatingIds.add(recipeId);
    }
  }

  /// Drops a recipe from the local awaiting queue after a successful Firestore rating.
  static void clearPending(String recipeId) {
    _pendingRatingIds.remove(recipeId);
    _pendingSnapshots.remove(recipeId);
    _ratedRecipeIds.add(recipeId);
  }

  /// Saves the cooker's rating (+ optional comment) and clears the pending flag.
  static void submitPendingRating(
    String recipeId,
    double score, {
    String? comment,
  }) {
    for (final recipe in _recipes) {
      if (recipe.id == recipeId) {
        recipe.satisfactionScore = score;
        final String? trimmed = comment?.trim();
        recipe.ratingComment =
            (trimmed == null || trimmed.isEmpty) ? null : trimmed;
        break;
      }
    }
    _pendingRatingIds.remove(recipeId);
    _ratedRecipeIds.add(recipeId);
  }

  /// Inserts a new recipe at the front of the in-memory list.
  static void addRecipe(RecipeModel recipe) {
    _recipes.insert(0, recipe);
  }

  static bool deleteRecipe(String recipeId) {
    final int before = _recipes.length;
    _recipes.removeWhere((RecipeModel r) => r.id == recipeId);
    return _recipes.length < before;
  }

  static RecipeModel? findById(String id) {
    for (final recipe in _recipes) {
      if (recipe.id == id) {
        return recipe;
      }
    }
    return null;
  }

  static final DietaryFlags _tofuFlags = DietaryFlagDetector.fromIngredients(
    const <String>[
      'Tofu',
      'Soy sauce',
      'Water',
      'Gochugaru',
      'Sugar',
      'Minced garlic',
      'Cooking oil',
    ],
  );
  static final DietaryFlags _pastaFlags = DietaryFlagDetector.fromIngredients(
    const <String>[
      'Pasta',
      'Bacon',
      'Sour kimchi',
      'Heavy cream',
      'Olive oil',
      'Minced garlic',
      'Parmesan',
    ],
  );
  static final DietaryFlags _soupFlags = DietaryFlagDetector.fromIngredients(
    const <String>[
      'Dried seaweed',
      'Beef',
      'Sesame oil',
      'Soup soy sauce',
      'Water',
      'Minced garlic',
    ],
  );
  static final DietaryFlags _broccoliFlags =
      DietaryFlagDetector.fromIngredients(
    const <String>['Broccoli', 'Garlic', 'Salt', 'Olive oil'],
  );
  static final DietaryFlags _galbiFlags = DietaryFlagDetector.fromIngredients(
    const <String>[
      'Beef short ribs',
      'Soy sauce',
      'Pear',
      'Sugar',
      'Sesame oil',
      'Garlic',
    ],
  );
  static final DietaryFlags _eggRiceFlags =
      DietaryFlagDetector.fromIngredients(
    const <String>['Rice', 'Butter', 'Egg', 'Soy sauce'],
  );

  static final List<RecipeModel> _handcraftedRecipes = <RecipeModel>[
    RecipeModel(
      id: 'mock-spicy-tofu-jorim',
      title: 'Spicy Braised Tofu',
      description:
          'Pan-seared tofu simmered in a soy–chili sauce until glossy. '
          'Great with rice and a fried egg on weeknights when you want '
          'something spicy and filling without much fuss.',
      authorId: currentUserId,
      username: 'Chulmin',
      authorTitle: 'K-Banchan Craftsman',
      imageUrl:
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 10,
      cookTimeMinutes: 20,
      cookingTimeMinutes: 30,
      difficulty: RecipeDifficulty.easy,
      dietaryFlags: _tofuFlags,
      systemTags: _tofuFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Tofu', amount: 400, unit: 'g'),
        Ingredient(name: 'Soy sauce', amount: 2, unit: 'tbsp'),
        Ingredient(name: 'Water', amount: 120, unit: 'ml'),
        Ingredient(
          name: 'Gochugaru',
          amount: 1,
          unit: 'tbsp',
          storeTip: "Trader Joe's Spice aisle",
        ),
        Ingredient(name: 'Sugar', amount: 1, unit: 'tsp'),
        Ingredient(name: 'Minced garlic', amount: 1, unit: 'tsp'),
        Ingredient(name: 'Cooking oil', amount: 1, unit: 'tbsp'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Cut tofu into bite-size pieces and sear until golden.',
        ),
        RecipeStep(
          stepNumber: 2,
          instruction: 'Pour in soy sauce, water, gochugaru, sugar, and garlic.',
        ),
        RecipeStep(
          stepNumber: 3,
          instruction: 'Simmer on medium-low until the sauce thickens.',
          timerMinutes: 5,
        ),
      ],
      satisfactionScore: 4.5,
      hashtags: <String>['Ricethiefguaranteed', 'Weeknightbanchan'],
      cookNote:
          'Next time use half a spoon less soy. Pat tofu dry for a better sear.',
      createdAt: DateTime(2026, 8, 12),
    ),
    RecipeModel(
      id: 'mock-kimchi-bacon-pasta',
      title: 'Kimchi Bacon Pasta',
      description:
          'Creamy pasta tossed with sour kimchi and crispy bacon. '
          'A quick fusion bowl that tastes like takeout but comes together '
          'in one pan after the pasta is boiled.',
      authorId: 'user_emily',
      username: 'Emily',
      authorTitle: 'Fusion Alchemist',
      imageUrl:
          'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 10,
      cookTimeMinutes: 25,
      cookingTimeMinutes: 35,
      difficulty: RecipeDifficulty.medium,
      dietaryFlags: _pastaFlags,
      systemTags: _pastaFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Pasta', amount: 200, unit: 'g'),
        Ingredient(name: 'Bacon', amount: 150, unit: 'g'),
        Ingredient(name: 'Sour kimchi', amount: 150, unit: 'g'),
        Ingredient(
          name: 'Heavy cream',
          amount: 120,
          unit: 'ml',
          storeTip: 'Dairy aisle at most US grocery stores',
        ),
        Ingredient(name: 'Olive oil', amount: 1, unit: 'tbsp'),
        Ingredient(name: 'Minced garlic', amount: 2, unit: 'tsp'),
        Ingredient(name: 'Parmesan', amount: 20, unit: 'g'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Boil pasta 1 minute under package time, then drain.',
        ),
        RecipeStep(
          stepNumber: 2,
          instruction: 'Crisp the bacon in olive oil.',
        ),
        RecipeStep(
          stepNumber: 3,
          instruction: 'Stir-fry kimchi and garlic, then add cream.',
        ),
        RecipeStep(
          stepNumber: 4,
          instruction: 'Toss with pasta and finish with parmesan.',
        ),
      ],
      remixCount: 2,
      satisfactionScore: 4.8,
      hashtags: <String>['Mustsharewithfriends', 'Fusion'],
      cookNote: 'Older kimchi tastes deeper. Milk + butter works if cream is out.',
      createdAt: DateTime(2026, 8, 20),
    ),
    RecipeModel(
      id: 'mock-beef-miyeokguk',
      title: 'Beef Seaweed Soup',
      description: 'Clear soup of soaked seaweed and beef in sesame oil.',
      authorId: 'user_alex',
      username: 'Alex',
      imageUrl:
          'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 15,
      cookTimeMinutes: 40,
      cookingTimeMinutes: 55,
      difficulty: RecipeDifficulty.medium,
      dietaryFlags: _soupFlags,
      systemTags: _soupFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Dried seaweed', amount: 20, unit: 'g'),
        Ingredient(name: 'Beef', amount: 200, unit: 'g'),
        Ingredient(name: 'Sesame oil', amount: 1, unit: 'tbsp'),
        Ingredient(
          name: 'Soup soy sauce',
          amount: 2,
          unit: 'tbsp',
          storeTip: 'Whole Foods Asian section',
        ),
        Ingredient(name: 'Water', amount: 1200, unit: 'ml'),
        Ingredient(name: 'Minced garlic', amount: 1, unit: 'tsp'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Soak dried seaweed, squeeze dry, and cut bite-size.',
        ),
        RecipeStep(
          stepNumber: 2,
          instruction: 'Sauté beef and seaweed in sesame oil.',
        ),
        RecipeStep(
          stepNumber: 3,
          instruction: 'Add water, soup soy, and garlic; simmer.',
          timerMinutes: 20,
        ),
      ],
      satisfactionScore: 4.2,
      hashtags: <String>['Easyweeknightbowl'],
      createdAt: DateTime(2026, 9, 1),
    ),
    RecipeModel(
      id: 'mock-garlic-broccoli',
      title: '5-Minute Garlic Broccoli',
      description:
          'Steam-sauté broccoli with garlic and salt. Dummy quick vegan side.',
      authorId: 'user_emily',
      username: 'Emily',
      authorTitle: 'Fusion Alchemist',
      imageUrl:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 3,
      cookTimeMinutes: 5,
      cookingTimeMinutes: 8,
      difficulty: RecipeDifficulty.easy,
      dietaryFlags: _broccoliFlags,
      systemTags: _broccoliFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Broccoli', amount: 300, unit: 'g'),
        Ingredient(name: 'Garlic', amount: 2, unit: 'tsp'),
        Ingredient(name: 'Salt', amount: 1, unit: 'tsp'),
        Ingredient(name: 'Olive oil', amount: 1, unit: 'tbsp'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Cut broccoli into florets.',
        ),
        RecipeStep(
          stepNumber: 2,
          instruction: 'Sauté garlic in oil, then steam-sauté broccoli 4–5 min.',
          timerMinutes: 5,
        ),
      ],
      satisfactionScore: 4.0,
      hashtags: <String>['Quick', 'Vegan', 'Dummyseed'],
      createdAt: DateTime(2026, 9, 5),
    ),
    RecipeModel(
      id: 'mock-overnight-galbi',
      title: 'Overnight LA Galbi',
      description:
          'Marinate flanken-cut short ribs overnight, then grill. Dummy hard recipe.',
      authorId: 'user_alex',
      username: 'Alex',
      imageUrl:
          'https://images.unsplash.com/photo-1529692236671-f1f6cf9683ba?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 40,
      cookTimeMinutes: 25,
      cookingTimeMinutes: 65,
      difficulty: RecipeDifficulty.hard,
      dietaryFlags: _galbiFlags,
      systemTags: _galbiFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Beef short ribs', amount: 1000, unit: 'g'),
        Ingredient(name: 'Soy sauce', amount: 80, unit: 'ml'),
        Ingredient(name: 'Pear', amount: 1, unit: 'piece'),
        Ingredient(name: 'Sugar', amount: 2, unit: 'tbsp'),
        Ingredient(name: 'Sesame oil', amount: 1, unit: 'tbsp'),
        Ingredient(name: 'Garlic', amount: 1, unit: 'tbsp'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Blend marinade and coat ribs. Chill overnight.',
        ),
        RecipeStep(
          stepNumber: 2,
          instruction: 'Grill over medium-high until caramelized.',
          timerMinutes: 12,
        ),
      ],
      satisfactionScore: 4.9,
      hashtags: <String>['Korean', 'Grill', 'Dummyseed'],
      createdAt: DateTime(2026, 9, 8),
    ),
    RecipeModel(
      id: 'mock-egg-rice',
      title: 'Butter Egg Rice',
      description: 'Hot rice, butter, soy, soft egg. Dummy medium weeknight bowl.',
      authorId: currentUserId,
      username: 'Chulmin',
      authorTitle: 'K-Banchan Craftsman',
      imageUrl:
          'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
      prepTimeMinutes: 5,
      cookTimeMinutes: 10,
      cookingTimeMinutes: 15,
      difficulty: RecipeDifficulty.medium,
      dietaryFlags: _eggRiceFlags,
      systemTags: _eggRiceFlags.toSystemTags(),
      ingredients: <Ingredient>[
        Ingredient(name: 'Rice', amount: 300, unit: 'g'),
        Ingredient(name: 'Butter', amount: 15, unit: 'g'),
        Ingredient(name: 'Egg', amount: 1, unit: 'piece'),
        Ingredient(name: 'Soy sauce', amount: 1, unit: 'tbsp'),
      ],
      steps: <RecipeStep>[
        RecipeStep(
          stepNumber: 1,
          instruction: 'Fry egg soft; melt butter into hot rice with soy.',
        ),
      ],
      satisfactionScore: 4.3,
      hashtags: <String>['Rice', 'Dummyseed'],
      createdAt: DateTime(2026, 9, 10),
    ),
  ];

  /// Declared after [_handcraftedRecipes] so static init order is safe.
  static final List<RecipeModel> _recipes = <RecipeModel>[
    ..._handcraftedRecipes,
    ..._buildBulkSeeds(targetTotal: 30),
  ];

  /// Extra seed cards so Explore/home filters have enough volume to test.
  static List<RecipeModel> _buildBulkSeeds({required int targetTotal}) {
    const List<String> images = <String>[
      'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1529692236671-f1f6cf9683ba?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1482049016688-2d3e1b311543?auto=format&fit=crop&w=800&q=80',
      'https://images.unsplash.com/photo-1473093295043-cdd812d0e601?auto=format&fit=crop&w=800&q=80',
    ];

    const List<({String uid, String username, String? title})> authors =
        <({String uid, String username, String? title})>[
      (uid: 'user_emily', username: 'Emily', title: 'Fusion Alchemist'),
      (uid: 'user_alex', username: 'Alex', title: null),
      (uid: 'user_sam', username: 'Sam', title: 'Weeknight Warrior'),
      (uid: 'user_jordan', username: 'Jordan', title: null),
      (uid: 'user_riley', username: 'Riley', title: 'Trader Joe Explorer'),
      (uid: 'user_casey', username: 'Casey', title: null),
    ];

    const List<({
      String title,
      String tag,
      List<String> ingredients,
      int prep,
      int cook,
      RecipeDifficulty difficulty,
    })> templates = <({
      String title,
      String tag,
      List<String> ingredients,
      int prep,
      int cook,
      RecipeDifficulty difficulty,
    })>[
      (
        title: 'Sesame Cucumber Salad',
        tag: 'Banchan',
        ingredients: <String>['Cucumber', 'Sesame oil', 'Salt', 'Garlic'],
        prep: 10,
        cook: 0,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Honey Soy Chicken Thighs',
        tag: 'Korean',
        ingredients: <String>['Chicken', 'Soy sauce', 'Honey', 'Garlic'],
        prep: 15,
        cook: 25,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Mushroom Rice Bowl',
        tag: 'Vegan',
        ingredients: <String>['Rice', 'Mushroom', 'Soy sauce', 'Sesame oil'],
        prep: 10,
        cook: 20,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Spicy Tuna Mayo Toast',
        tag: 'Quick',
        ingredients: <String>['Bread', 'Tuna', 'Mayonnaise', 'Gochugaru'],
        prep: 5,
        cook: 5,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Potato Pancake Stack',
        tag: 'Korean',
        ingredients: <String>['Potato', 'Egg', 'Flour', 'Oil'],
        prep: 20,
        cook: 15,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Tomato Egg Stir-Fry',
        tag: 'Chinese',
        ingredients: <String>['Tomato', 'Egg', 'Oil', 'Sugar'],
        prep: 8,
        cook: 10,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Crispy Gochujang Wings',
        tag: 'Party',
        ingredients: <String>['Chicken wings', 'Gochujang', 'Honey', 'Garlic'],
        prep: 20,
        cook: 40,
        difficulty: RecipeDifficulty.hard,
      ),
      (
        title: 'Lentil Coconut Curry',
        tag: 'Vegan',
        ingredients: <String>['Lentils', 'Coconut milk', 'Onion', 'Curry powder'],
        prep: 15,
        cook: 35,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Avocado Toast Deluxe',
        tag: 'Breakfast',
        ingredients: <String>['Bread', 'Avocado', 'Egg', 'Salt'],
        prep: 5,
        cook: 8,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Shrimp Garlic Noodles',
        tag: 'Seafood',
        ingredients: <String>['Noodles', 'Shrimp', 'Garlic', 'Butter'],
        prep: 12,
        cook: 15,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Doenjang Jjigae Pot',
        tag: 'Korean',
        ingredients: <String>['Doenjang', 'Tofu', 'Zucchini', 'Pork'],
        prep: 15,
        cook: 25,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Peanut Soba Salad',
        tag: 'Lunch',
        ingredients: <String>['Soba', 'Peanut butter', 'Soy sauce', 'Cucumber'],
        prep: 15,
        cook: 10,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Slow Braised Pork Belly',
        tag: 'Weekend',
        ingredients: <String>['Pork belly', 'Soy sauce', 'Sugar', 'Ginger'],
        prep: 30,
        cook: 90,
        difficulty: RecipeDifficulty.hard,
      ),
      (
        title: 'Corn Cheese Skillet',
        tag: 'Fusion',
        ingredients: <String>['Corn', 'Cheese', 'Mayonnaise', 'Butter'],
        prep: 5,
        cook: 12,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Fish Cake Stir-Fry',
        tag: 'Banchan',
        ingredients: <String>['Fish cake', 'Onion', 'Soy sauce', 'Oil'],
        prep: 10,
        cook: 10,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Bibimbap Base Bowl',
        tag: 'Korean',
        ingredients: <String>['Rice', 'Spinach', 'Carrot', 'Egg', 'Gochujang'],
        prep: 25,
        cook: 20,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Miso Butter Corn',
        tag: 'Side',
        ingredients: <String>['Corn', 'Miso', 'Butter', 'Salt'],
        prep: 5,
        cook: 10,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Black Bean Tacos',
        tag: 'Mexican',
        ingredients: <String>['Black beans', 'Tortilla', 'Avocado', 'Onion'],
        prep: 10,
        cook: 15,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Soy Butter Pasta',
        tag: 'Fusion',
        ingredients: <String>['Pasta', 'Butter', 'Soy sauce', 'Garlic'],
        prep: 5,
        cook: 15,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Roasted Sweet Potato',
        tag: 'Mealprep',
        ingredients: <String>['Sweet potato', 'Olive oil', 'Salt', 'Pepper'],
        prep: 10,
        cook: 40,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Clam Garlic Soup',
        tag: 'Seafood',
        ingredients: <String>['Clam', 'Garlic', 'White wine', 'Butter'],
        prep: 20,
        cook: 25,
        difficulty: RecipeDifficulty.hard,
      ),
      (
        title: 'Chickpea Salad Wrap',
        tag: 'Lunch',
        ingredients: <String>['Chickpeas', 'Yogurt', 'Tortilla', 'Cucumber'],
        prep: 15,
        cook: 0,
        difficulty: RecipeDifficulty.easy,
      ),
      (
        title: 'Japchae Glass Noodles',
        tag: 'Korean',
        ingredients: <String>['Glass noodles', 'Spinach', 'Beef', 'Soy sauce'],
        prep: 25,
        cook: 20,
        difficulty: RecipeDifficulty.medium,
      ),
      (
        title: 'Banana Oat Pancakes',
        tag: 'Breakfast',
        ingredients: <String>['Banana', 'Oats', 'Egg', 'Milk'],
        prep: 10,
        cook: 15,
        difficulty: RecipeDifficulty.easy,
      ),
    ];

    final int need = targetTotal - _handcraftedRecipes.length;
    if (need <= 0) {
      return const <RecipeModel>[];
    }

    final List<RecipeModel> extras = <RecipeModel>[];
    for (int i = 0; i < need && i < templates.length; i++) {
      final template = templates[i];
      final author = authors[i % authors.length];
      final DietaryFlags flags =
          DietaryFlagDetector.fromIngredients(template.ingredients);
      extras.add(
        RecipeModel(
          id: 'mock-bulk-${i + 1}',
          title: template.title,
          description:
              'Seed recipe for feed/filter testing. ${template.title} — '
              'dummy data, swap ingredients freely when you fork.',
          authorId: author.uid,
          username: author.username,
          authorTitle: author.title,
          imageUrl: images[i % images.length],
          prepTimeMinutes: template.prep,
          cookTimeMinutes: template.cook,
          cookingTimeMinutes: template.prep + template.cook,
          difficulty: template.difficulty,
          dietaryFlags: flags,
          systemTags: flags.toSystemTags(),
          ingredients: template.ingredients
              .map(
                (String name) => Ingredient(
                  name: name,
                  amount: 1,
                  unit: 'portion',
                ),
              )
              .toList(),
          steps: <RecipeStep>[
            RecipeStep(
              stepNumber: 1,
              instruction: 'Prep ingredients for ${template.title}.',
            ),
            RecipeStep(
              stepNumber: 2,
              instruction: 'Cook until done. Season to taste.',
              timerMinutes: template.cook > 0 ? template.cook : null,
            ),
          ],
          satisfactionScore: 3.8 + (i % 12) * 0.1,
          hashtags: <String>[template.tag, 'Dummyseed', 'Seedpack'],
          createdAt: DateTime(2026, 9, 12).add(Duration(days: i)),
        ),
      );
    }
    return extras;
  }
}
