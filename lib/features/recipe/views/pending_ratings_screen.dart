import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/user_provider.dart';
import '../models/recipe_model.dart';
import '../services/mock_recipe_service.dart';
import '../services/recipe_service.dart';
import 'rate_recipe_screen.dart';

/// List of recipes waiting for a post-cook rating (opened from Settings).
class PendingRatingsScreen extends StatefulWidget {
  const PendingRatingsScreen({super.key});

  @override
  State<PendingRatingsScreen> createState() => _PendingRatingsScreenState();
}

class _PendingRatingsScreenState extends State<PendingRatingsScreen> {
  bool _loading = true;
  List<RecipeModel> _pending = const <RecipeModel>[];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final List<String> ids =
        context.read<UserProvider>().currentUser.pendingRatingIds;
    List<RecipeModel> list = const <RecipeModel>[];
    try {
      list = await RecipeService.instance.getRecipesByIds(ids);
    } catch (_) {
      list = MockRecipeService.getPendingRatings();
    }
    // Keep local snapshots for ids not yet found (just cooked).
    for (final String id in ids) {
      if (list.any((RecipeModel r) => r.id == id)) {
        continue;
      }
      final RecipeModel? snap = MockRecipeService.findById(id);
      // findById only searches mock seeds — also check pending snapshots via getPending
      for (final RecipeModel r in MockRecipeService.getPendingRatings()) {
        if (r.id == id && !list.any((RecipeModel x) => x.id == id)) {
          list = <RecipeModel>[...list, r];
        }
      }
      if (snap != null && !list.any((RecipeModel x) => x.id == id)) {
        list = <RecipeModel>[...list, snap];
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _pending = list;
      _loading = false;
    });
  }

  Future<void> _openRate(RecipeModel recipe) async {
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RateRecipeScreen(recipe: recipe),
      ),
    );
    if (saved != null && mounted) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Awaiting your rating'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _pending.isEmpty
              ? Center(
                  child: Text(
                    'Nothing waiting.\nFinish Cooking Mode to add items here.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _pending.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final RecipeModel r = _pending[index];
                    return Material(
                      color: AppColors.swapHighlightLight,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        leading: const Icon(
                          Icons.star_outline,
                          color: AppColors.swapHighlight,
                        ),
                        title: Text(r.title, style: AppTextStyles.body),
                        subtitle: const Text('Tap to rate & comment'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openRate(r),
                      ),
                    );
                  },
                ),
    );
  }
}
