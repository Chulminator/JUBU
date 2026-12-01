/// Cooking difficulty shown on recipes.
enum RecipeDifficulty {
  easy,
  medium,
  hard,
}

extension RecipeDifficultyX on RecipeDifficulty {
  String get firestoreValue {
    switch (this) {
      case RecipeDifficulty.easy:
        return 'easy';
      case RecipeDifficulty.medium:
        return 'medium';
      case RecipeDifficulty.hard:
        return 'hard';
    }
  }

  String get label {
    switch (this) {
      case RecipeDifficulty.easy:
        return 'Easy';
      case RecipeDifficulty.medium:
        return 'Medium';
      case RecipeDifficulty.hard:
        return 'Hard';
    }
  }

  static RecipeDifficulty fromFirestore(String? raw) {
    switch (raw) {
      case 'easy':
        return RecipeDifficulty.easy;
      case 'hard':
        return RecipeDifficulty.hard;
      case 'medium':
      case 'mid':
      default:
        return RecipeDifficulty.medium;
    }
  }
}

/// Keys used for Explore filters and the dietary guide.
enum DietaryFlagKind {
  nutFree,
  wheatFree,
  dairyFree,
  eggFree,
  soyFree,
  shellfishFree,
  vegetarian,
  vegan,
  pregnancySafe,
}

/// Catalog entry for UI (filters, guide, search synonyms).
class DietaryFlagInfo {
  const DietaryFlagInfo({
    required this.kind,
    required this.label,
    required this.shortLabel,
    required this.meaning,
    required this.searchTerms,
  });

  final DietaryFlagKind kind;
  final String label;
  final String shortLabel;
  final String meaning;

  /// Lowercase terms that match this flag in free-text search.
  final List<String> searchTerms;
}

/// Shared copy for legal / safety messaging around auto dietary tags.
class DietaryDisclaimer {
  DietaryDisclaimer._();

  static const String short =
      'Dietary tags are auto-detected from ingredient text. '
      'They are estimates only — not allergy, medical, or pregnancy advice. '
      'Always check labels and ask a qualified professional when it matters.';

  static const String banner =
      'Filters use auto tags — not a guarantee. Tap Learn more.';

  static const String createNote =
      'Dietary tags (nut-free, dairy-free, pregnancy-friendly, etc.) are '
      'detected automatically from ingredient names when you save. '
      'They are estimates only and may be wrong. Do not treat them as '
      'allergy, medical, or pregnancy advice.';

  static const String detailNote =
      'Auto-detected from listed ingredients. Not verified for allergens, '
      'cross-contamination, or medical diets. Pregnancy-friendly is a '
      'heuristic only — not clinical advice.';

  static const String guideIntro =
      'JUBU marks recipes with dietary tags by scanning the ingredient '
      'names you (or another cook) typed. This is a convenience heuristic, '
      'not a certified allergen database and not medical advice.';

  static const String guideLegal =
      'Important: tags may be incomplete or incorrect. Hidden allergens, '
      'brand formulations, cross-contamination, regional naming, and typos '
      'are not covered. Do not rely on JUBU to avoid allergic reactions, '
      'manage a medical condition, or guide pregnancy nutrition.\n\n'
      'Always read packaging and ingredient lists yourself. If you have '
      'allergies, intolerances, or health concerns, consult a qualified '
      'healthcare professional or registered dietitian.\n\n'
      'By using dietary filters and tags, you acknowledge that JUBU and its '
      'contributors are not responsible for adverse reactions or health '
      'outcomes related to how you interpret these estimates.';
}

extension DietaryFlagKindX on DietaryFlagKind {
  DietaryFlagInfo get info {
    switch (this) {
      case DietaryFlagKind.nutFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.nutFree,
          label: 'Nut-free',
          shortLabel: 'Nut-free',
          meaning:
              'No common peanut or tree-nut keywords found in ingredient names '
              '(e.g. almond, cashew, peanut). Does not cover traces or oils '
              'unless the cook wrote them.',
          searchTerms: <String>[
            'nut-free',
            'nut free',
            'nutfree',
            'peanut-free',
            'peanut free',
          ],
        );
      case DietaryFlagKind.wheatFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.wheatFree,
          label: 'Wheat-free',
          shortLabel: 'Wheat-free',
          meaning:
              'No common wheat / flour / pasta / soy-sauce style keywords. '
              'Not the same as certified gluten-free; other gluten sources '
              'may still be present.',
          searchTerms: <String>[
            'wheat-free',
            'wheat free',
            'wheatfree',
            'gluten-free',
            'gluten free',
          ],
        );
      case DietaryFlagKind.dairyFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.dairyFree,
          label: 'Dairy-free',
          shortLabel: 'Dairy-free',
          meaning:
              'No milk, cream, butter, cheese, yogurt, or similar words in '
              'ingredients. Hidden dairy (whey in processed foods) may be missed.',
          searchTerms: <String>[
            'dairy-free',
            'dairy free',
            'dairyfree',
            'lactose-free',
            'lactose free',
          ],
        );
      case DietaryFlagKind.eggFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.eggFree,
          label: 'Egg-free',
          shortLabel: 'Egg-free',
          meaning:
              'No egg / mayo / meringue keywords. Does not prove a recipe is '
              'safe for egg allergy.',
          searchTerms: <String>[
            'egg-free',
            'egg free',
            'eggfree',
          ],
        );
      case DietaryFlagKind.soyFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.soyFree,
          label: 'Soy-free',
          shortLabel: 'Soy-free',
          meaning:
              'No soy, tofu, miso, edamame, tempeh, or soy sauce keywords. '
              'Processed additives with soy may still appear under other names.',
          searchTerms: <String>[
            'soy-free',
            'soy free',
            'soyfree',
          ],
        );
      case DietaryFlagKind.shellfishFree:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.shellfishFree,
          label: 'Shellfish-free',
          shortLabel: 'Shellfish-free',
          meaning:
              'No shrimp, crab, lobster, clam, mussel, oyster, scallop, or '
              'similar keywords. Fish (non-shellfish) is tracked separately '
              'for vegetarian/vegan only.',
          searchTerms: <String>[
            'shellfish-free',
            'shellfish free',
            'shellfishfree',
          ],
        );
      case DietaryFlagKind.vegetarian:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.vegetarian,
          label: 'Vegetarian',
          shortLabel: 'Vegetarian',
          meaning:
              'No meat, poultry, fish, or shellfish keywords. Eggs and dairy '
              'may still be present. Broth or animal-derived additives may '
              'be missed if not named clearly.',
          searchTerms: <String>[
            'vegetarian',
            'veggie',
          ],
        );
      case DietaryFlagKind.vegan:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.vegan,
          label: 'Vegan',
          shortLabel: 'Vegan',
          meaning:
              'Vegetarian plus no dairy or egg keywords. Honey, gelatin, and '
              'other animal products may be missed if not listed as such.',
          searchTerms: <String>[
            'vegan',
            'plant-based',
            'plant based',
          ],
        );
      case DietaryFlagKind.pregnancySafe:
        return const DietaryFlagInfo(
          kind: DietaryFlagKind.pregnancySafe,
          label: 'Pregnancy-friendly',
          shortLabel: 'Pregnancy',
          meaning:
              'Heuristic only: no alcohol, raw fish/sushi, raw egg, high-mercury '
              'fish keywords, soft/unpasteurized cheese, or similar terms. '
              'Not medical advice and not a complete pregnancy-safety check.',
          searchTerms: <String>[
            'pregnancy',
            'pregnancy-friendly',
            'pregnancy friendly',
            'pregnant',
          ],
        );
    }
  }
}

/// Allergy / diet signals inferred from ingredient names (heuristic, not medical advice).
class DietaryFlags {
  const DietaryFlags({
    this.nutFree = true,
    this.wheatFree = true,
    this.dairyFree = true,
    this.eggFree = true,
    this.soyFree = true,
    this.shellfishFree = true,
    this.vegetarian = true,
    this.vegan = true,
    this.pregnancySafe = true,
  });

  final bool nutFree;
  final bool wheatFree;
  final bool dairyFree;
  final bool eggFree;
  final bool soyFree;
  final bool shellfishFree;
  final bool vegetarian;
  final bool vegan;

  /// Heuristic only — not a clinical guarantee.
  final bool pregnancySafe;

  /// Label order on recipe chips (full catalog).
  static const List<DietaryFlagKind> filterOrder = DietaryFlagKind.values;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'nutFree': nutFree,
        'wheatFree': wheatFree,
        'dairyFree': dairyFree,
        'eggFree': eggFree,
        'soyFree': soyFree,
        'shellfishFree': shellfishFree,
        'vegetarian': vegetarian,
        'vegan': vegan,
        'pregnancySafe': pregnancySafe,
      };

  factory DietaryFlags.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const DietaryFlags();
    }
    return DietaryFlags(
      nutFree: map['nutFree'] as bool? ?? true,
      wheatFree: map['wheatFree'] as bool? ?? true,
      dairyFree: map['dairyFree'] as bool? ?? true,
      eggFree: map['eggFree'] as bool? ?? true,
      soyFree: map['soyFree'] as bool? ?? true,
      shellfishFree: map['shellfishFree'] as bool? ?? true,
      vegetarian: map['vegetarian'] as bool? ?? true,
      vegan: map['vegan'] as bool? ?? true,
      pregnancySafe: map['pregnancySafe'] as bool? ?? true,
    );
  }

  bool isSet(DietaryFlagKind kind) {
    switch (kind) {
      case DietaryFlagKind.nutFree:
        return nutFree;
      case DietaryFlagKind.wheatFree:
        return wheatFree;
      case DietaryFlagKind.dairyFree:
        return dairyFree;
      case DietaryFlagKind.eggFree:
        return eggFree;
      case DietaryFlagKind.soyFree:
        return soyFree;
      case DietaryFlagKind.shellfishFree:
        return shellfishFree;
      case DietaryFlagKind.vegetarian:
        return vegetarian;
      case DietaryFlagKind.vegan:
        return vegan;
      case DietaryFlagKind.pregnancySafe:
        return pregnancySafe;
    }
  }

  /// AND filter: recipe must have every selected flag set.
  bool matchesAll(Set<DietaryFlagKind> required) {
    if (required.isEmpty) {
      return true;
    }
    for (final DietaryFlagKind kind in required) {
      if (!isSet(kind)) {
        return false;
      }
    }
    return true;
  }

  /// True if free-text query matches any active flag label / synonym.
  bool matchesSearchQuery(String queryLower) {
    if (queryLower.isEmpty) {
      return false;
    }
    for (final DietaryFlagKind kind in DietaryFlagKind.values) {
      if (!isSet(kind)) {
        continue;
      }
      final DietaryFlagInfo info = kind.info;
      if (info.label.toLowerCase().contains(queryLower) ||
          info.shortLabel.toLowerCase().contains(queryLower)) {
        return true;
      }
      for (final String term in info.searchTerms) {
        if (term.contains(queryLower) || queryLower.contains(term)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Hidden filter tags derived from flags (not shown as user hashtags).
  List<String> toSystemTags() {
    final List<String> tags = <String>[];
    if (nutFree) {
      tags.add('sys_nut_free');
    }
    if (wheatFree) {
      tags.add('sys_wheat_free');
    }
    if (dairyFree) {
      tags.add('sys_dairy_free');
    }
    if (eggFree) {
      tags.add('sys_egg_free');
    }
    if (soyFree) {
      tags.add('sys_soy_free');
    }
    if (shellfishFree) {
      tags.add('sys_shellfish_free');
    }
    if (vegetarian) {
      tags.add('sys_vegetarian');
    }
    if (vegan) {
      tags.add('sys_vegan');
    }
    if (pregnancySafe) {
      tags.add('sys_pregnancy_safe');
    }
    return tags;
  }

  /// Short labels for chips on the recipe detail screen.
  List<String> toDisplayLabels() {
    final List<String> labels = <String>[];
    for (final DietaryFlagKind kind in filterOrder) {
      if (!isSet(kind)) {
        continue;
      }
      // Prefer vegan over vegetarian when both are true.
      if (kind == DietaryFlagKind.vegetarian && vegan) {
        continue;
      }
      labels.add(kind.info.label);
    }
    return labels;
  }
}

/// Explore search chips under the query field.
///
/// Today this is a static starter set. Later it should come from the cook's
/// taste / diet preferences (not a fixed full catalog every time).
class ExploreDietarySuggestions {
  ExploreDietarySuggestions._();

  /// Suggested filter keywords for Explore. Pass prefs when personalization lands.
  static List<DietaryFlagKind> forUser({
    List<String> preferredCuisines = const <String>[],
  }) {
    // Later: reorder / swap chips from preferredCuisines + diet taste.
    // Keeping the reference so the personalization call site stays wired.
    if (preferredCuisines.isEmpty) {
      return List<DietaryFlagKind>.from(DietaryFlags.filterOrder);
    }
    return List<DietaryFlagKind>.from(DietaryFlags.filterOrder);
  }
}

/// Scans ingredient names and builds [DietaryFlags] + system tags.
class DietaryFlagDetector {
  DietaryFlagDetector._();

  static final List<String> _nuts = <String>[
    'almond',
    'cashew',
    'walnut',
    'pecan',
    'pistachio',
    'hazelnut',
    'macadamia',
    'peanut',
    'peanuts',
    'tree nut',
    'nut butter',
    'nutella',
  ];

  static final List<String> _wheat = <String>[
    'wheat',
    'flour',
    'bread',
    'pasta',
    'noodle',
    'noodles',
    'breadcrumb',
    'breadcrumbs',
    'seitan',
    'couscous',
    'ramen',
    'udon',
    'spaghetti',
    'macaroni',
    'tortilla',
    'soy sauce', // often contains wheat
    'worcestershire',
  ];

  static final List<String> _dairy = <String>[
    'milk',
    'cream',
    'butter',
    'cheese',
    'yogurt',
    'yoghurt',
    'parmesan',
    'mozzarella',
    'cheddar',
    'whey',
    'ghee',
    'half and half',
  ];

  static final List<String> _egg = <String>[
    'egg',
    'eggs',
    'mayonnaise',
    'mayo',
    'meringue',
  ];

  static final List<String> _soy = <String>[
    'soy',
    'soya',
    'tofu',
    'edamame',
    'miso',
    'tempeh',
    'soy sauce',
    'soybean',
  ];

  static final List<String> _shellfish = <String>[
    'shrimp',
    'prawn',
    'crab',
    'lobster',
    'clam',
    'mussel',
    'oyster',
    'scallop',
    'shellfish',
    'crawfish',
    'krill',
  ];

  static final List<String> _meatFish = <String>[
    'beef',
    'pork',
    'chicken',
    'turkey',
    'lamb',
    'bacon',
    'ham',
    'sausage',
    'fish',
    'salmon',
    'tuna',
    'anchovy',
    'anchovies',
    'cod',
    'mackerel',
    'meat',
  ];

  static final List<String> _pregnancyRisk = <String>[
    'alcohol',
    'wine',
    'beer',
    'soju',
    'raw fish',
    'sashimi',
    'sushi',
    'raw egg',
    'uncooked',
    'liver',
    'shark',
    'swordfish',
    'king mackerel',
    'soft cheese',
    'unpasteurized',
  ];

  static bool _containsAny(String text, List<String> keywords) {
    for (final String k in keywords) {
      if (text.contains(k)) {
        return true;
      }
    }
    return false;
  }

  static DietaryFlags fromIngredients(Iterable<String> ingredientNames) {
    bool nutFree = true;
    bool wheatFree = true;
    bool dairyFree = true;
    bool eggFree = true;
    bool soyFree = true;
    bool shellfishFree = true;
    bool vegetarian = true;
    bool vegan = true;
    bool pregnancySafe = true;

    for (final String raw in ingredientNames) {
      final String text = raw.trim().toLowerCase();
      if (text.isEmpty) {
        continue;
      }
      if (_containsAny(text, _nuts)) {
        nutFree = false;
      }
      if (_containsAny(text, _wheat)) {
        wheatFree = false;
      }
      if (_containsAny(text, _dairy)) {
        dairyFree = false;
        vegan = false;
      }
      if (_containsAny(text, _egg)) {
        eggFree = false;
        vegan = false;
      }
      if (_containsAny(text, _soy)) {
        soyFree = false;
      }
      if (_containsAny(text, _shellfish)) {
        shellfishFree = false;
        vegetarian = false;
        vegan = false;
      }
      if (_containsAny(text, _meatFish)) {
        vegetarian = false;
        vegan = false;
      }
      if (_containsAny(text, _pregnancyRisk)) {
        pregnancySafe = false;
      }
    }

    if (!vegetarian) {
      vegan = false;
    }

    return DietaryFlags(
      nutFree: nutFree,
      wheatFree: wheatFree,
      dairyFree: dairyFree,
      eggFree: eggFree,
      soyFree: soyFree,
      shellfishFree: shellfishFree,
      vegetarian: vegetarian,
      vegan: vegan,
      pregnancySafe: pregnancySafe,
    );
  }
}
