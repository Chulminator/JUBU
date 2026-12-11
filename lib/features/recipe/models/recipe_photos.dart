/// Stand-in food photos for covers that are empty or point at a dead link.
class RecipePhotos {
  RecipePhotos._();

  static const String bowl =
      'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=80';
  static const String saladPlate =
      'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?auto=format&fit=crop&w=800&q=80';

  /// Unsplash ids that now return 404. Kept so old saved posts still get a photo.
  static const Map<String, String> replacements = <String, String>{
    'https://images.unsplash.com/photo-1547592166-23acba624cda?auto=format&fit=crop&w=800&q=80':
        bowl,
    'https://images.unsplash.com/photo-1628773825362-6909412229bc?auto=format&fit=crop&w=800&q=80':
        saladPlate,
  };

  static const List<String> urls = <String>[
    'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=800&q=80',
    bowl,
    'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1529692236671-f1f6cf9683ba?auto=format&fit=crop&w=800&q=80',
    saladPlate,
    'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1482049016688-2d3e1b311543?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1473093295043-cdd812d0e601?auto=format&fit=crop&w=800&q=80',
  ];

  static const List<String> assets = <String>[
    'assets/food/food_01.jpg',
    'assets/food/food_02.jpg',
    'assets/food/food_03.jpg',
    'assets/food/food_04.jpg',
    'assets/food/food_05.jpg',
    'assets/food/food_06.jpg',
    'assets/food/food_07.jpg',
    'assets/food/food_08.jpg',
    'assets/food/food_09.jpg',
    'assets/food/food_10.jpg',
  ];

  static int _index(String key, int length) {
    final String trimmed = key.trim();
    final int hash = (trimmed.isEmpty ? 'jubu' : trimmed).hashCode & 0x7fffffff;
    return hash % length;
  }

  static String urlFor(String key) => urls[_index(key, urls.length)];

  static String assetFor(String key) => assets[_index(key, assets.length)];

  /// Empty covers get a working photo. Known dead links are swapped.
  static String repair(String? raw, String key) {
    final String url = (raw ?? '').trim();
    if (url.isEmpty) {
      return urlFor(key);
    }
    return replacements[url] ?? url;
  }
}
