import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/jubu_photo.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/unit_converter.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/views/title_badge_unlock_screen.dart';
import '../../cooking_mode/views/cooking_mode_screen.dart';
import '../../messages/views/messages_screen.dart';
import '../../moderation/views/moderation_actions.dart';
import 'cook_profile_screen.dart';
import 'create_recipe_screen.dart';
import 'dietary_guide_screen.dart';
import 'recipe_comments_section.dart';
import 'recipe_versions_screen.dart';
import '../models/dietary_flags.dart';
import '../models/recipe_model.dart';
import '../services/recipe_service.dart';

/// Vertical recipe detail: overview, servings scaler, ingredients, steps.
class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required this.recipe});

  final RecipeModel recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late RecipeModel _recipe;
  late int _servings;
  bool _deleteBusy = false;
  bool _openingParent = false;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _servings = _recipe.servings < 1 ? 2 : _recipe.servings;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final String me = context.read<UserProvider>().currentUser.uid;
      if (_recipe.authorId.isEmpty || _recipe.authorId == me) {
        return;
      }
      context.read<UserProvider>().alignFollowLink(_recipe.authorId);
    });
  }

  double get _scale {
    final int base = _recipe.servings < 1 ? 2 : _recipe.servings;
    return _servings / base;
  }

  Widget _coverImage() {
    return JubuPhoto(url: _recipe.imageUrl, fillerKey: _recipe.id);
  }

  bool get _isAuthor {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null &&
        uid.isNotEmpty &&
        uid == _recipe.authorId;
  }

  String _timeDifficultyLine(RecipeModel recipe) {
    final int prep = recipe.prepTimeMinutes;
    final int cook = recipe.cookTimeMinutes > 0
        ? recipe.cookTimeMinutes
        : recipe.cookingTimeMinutes;
    final StringBuffer buf = StringBuffer();
    if (prep > 0) {
      buf.write('Prep ${prep}m');
    }
    if (cook > 0) {
      if (buf.isNotEmpty) {
        buf.write(' · ');
      }
      buf.write('Cook ${cook}m');
    }
    if (buf.isEmpty) {
      buf.write('${recipe.cookingTimeMinutes} min');
    }
    buf.write(' · ${recipe.difficulty.label}');
    return buf.toString();
  }

  String _versionsLabel(int count) {
    if (count == 1) {
      return '1 version';
    }
    return '$count versions';
  }

  Future<void> _openVersions() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RecipeVersionsScreen(parent: _recipe),
      ),
    );
  }

  Future<void> _openParent() async {
    final String? parentId = _recipe.parentRecipeId?.trim();
    if (_openingParent || parentId == null || parentId.isEmpty) {
      return;
    }
    setState(() => _openingParent = true);
    RecipeModel? parent;
    try {
      parent = await RecipeService.instance.getRecipe(parentId);
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() => _openingParent = false);
    if (parent == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That recipe is no longer available.')),
      );
      return;
    }
    final String me = context.read<UserProvider>().currentUser.uid;
    if (!parent.isPublic && parent.authorId != me) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This recipe is private.')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipe: parent!),
      ),
    );
  }

  Future<void> _openEdit() async {
    final RecipeModel? result = await Navigator.of(context).push<RecipeModel?>(
      MaterialPageRoute<RecipeModel?>(
        builder: (_) => CreateRecipeScreen(existing: _recipe),
      ),
    );
    if (!mounted || result == null) {
      return;
    }
    setState(() {
      _recipe = result;
      _servings = _recipe.servings < 1 ? 2 : _recipe.servings;
    });
  }

  Future<void> _openInspired() async {
    await Navigator.of(context).push<RecipeModel?>(
      MaterialPageRoute<RecipeModel?>(
        builder: (_) => CreateRecipeScreen(inspiredBy: _recipe),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    if (_deleteBusy || !_isAuthor) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete post?'),
          content: const Text(
            'This permanently removes the recipe from JUBU. '
            'This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                'Delete',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _deleteBusy = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await RecipeService.instance.deleteRecipe(_recipe.id);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Post deleted.')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _deleteBusy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete: $e', maxLines: 4)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final isImperial =
        context.watch<UserProvider>().currentUser.preferImperial;
    final int baseServings = recipe.servings < 1 ? 2 : recipe.servings;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: Text(recipe.title),
        actions: <Widget>[
          if (_isAuthor) ...<Widget>[
            IconButton(
              tooltip: 'Edit post',
              onPressed: _openEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete post',
              onPressed: _deleteBusy ? null : _confirmDelete,
              icon: _deleteBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.onPrimary,
                      ),
                    )
                  : const Icon(Icons.delete_outline),
            ),
          ] else if (recipe.authorId.trim().isNotEmpty)
            IconButton(
              tooltip: 'Report or block',
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                showModerationMenu(
                  context,
                  targetUid: recipe.authorId,
                  recipeId: recipe.id,
                  handle: recipe.username,
                  onBlocked: () {
                    if (mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 200,
              width: double.infinity,
              child: _coverImage(),
            ),
          ),
          const SizedBox(height: 12),
          Text(recipe.title, style: AppTextStyles.title),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: AppTextStyles.bodySmall,
              children: <InlineSpan>[
                TextSpan(text: _timeDifficultyLine(recipe)),
                if (recipe.remixCount > 0)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: GestureDetector(
                      onTap: _openVersions,
                      child: Text(
                        ' · ${_versionsLabel(recipe.remixCount)}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.secondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!recipe.isPublic) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Private. Only you can see this recipe.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (recipe.parentRecipeId != null &&
              recipe.parentRecipeId!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _openingParent ? null : _openParent,
              child: Text(
                'Inspired by another cook on JUBU',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.secondary,
                ),
              ),
            ),
          ],
          if (recipe.dietaryFlags.toDisplayLabels().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: recipe.dietaryFlags
                  .toDisplayLabels()
                  .map(
                    (String label) => Chip(
                      label: Text(label, style: AppTextStyles.bodySmall),
                      backgroundColor: AppColors.secondaryLight,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),
            Text(
              DietaryDisclaimer.detailNote,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DietaryGuideScreen(),
                    ),
                  );
                },
                child: const Text('Learn what tags mean'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (recipe.authorId.trim().isEmpty) {
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CookProfileScreen(
                          authorId: recipe.authorId,
                          fallbackUsername: recipe.username,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    '@${recipe.username}',
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              if (recipe.authorTitle != null &&
                  recipe.authorTitle!.trim().isNotEmpty)
                Text(
                  recipe.authorTitle!,
                  textAlign: TextAlign.right,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          Builder(
            builder: (BuildContext context) {
              final UserProvider users = context.watch<UserProvider>();
              final String me = users.currentUser.uid;
              if (recipe.authorId.isEmpty || recipe.authorId == me) {
                return const SizedBox.shrink();
              }
              final bool following = users.isFollowing(recipe.authorId);
              if (users.isBlocked(recipe.authorId)) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'You blocked this cook. Unblock them to follow or message.',
                    style: AppTextStyles.bodySmall,
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: () async {
                        final bool hadFollowBadge = users.currentUser.titleBadges
                            .contains('Fusion Alchemist');
                        final bool saved =
                            await users.toggleFollow(recipe.authorId);
                        if (!context.mounted) {
                          return;
                        }
                        if (!saved) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not update follow.'),
                            ),
                          );
                          return;
                        }
                        final bool unlocked = !hadFollowBadge &&
                            users.currentUser.titleBadges
                                .contains('Fusion Alchemist');
                        if (unlocked) {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const TitleBadgeUnlockScreen(
                                badgeName: 'Fusion Alchemist',
                              ),
                            ),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                      ),
                      child: Text(following ? 'Following' : 'Follow'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatThreadScreen(
                                peerName: recipe.username,
                                peerId: recipe.authorId,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Message'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              ...List<Widget>.generate(5, (int i) {
                final double score = recipe.satisfactionScore;
                final int fullStars = score.floor();
                final bool hasHalf = (score - fullStars) >= 0.5;
                if (i < fullStars) {
                  return const Icon(
                    Icons.star_rounded,
                    color: AppColors.swapHighlight,
                    size: 22,
                  );
                }
                if (i == fullStars && hasHalf) {
                  return const Icon(
                    Icons.star_half_rounded,
                    color: AppColors.swapHighlight,
                    size: 22,
                  );
                }
                return const Icon(
                  Icons.star_outline_rounded,
                  color: AppColors.swapHighlight,
                  size: 22,
                );
              }),
              const SizedBox(width: 8),
              Text(
                recipe.satisfactionScore.toStringAsFixed(1),
                style: AppTextStyles.body.copyWith(
                  color: AppColors.swapHighlight,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (recipe.ratingComment != null &&
              recipe.ratingComment!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '“${recipe.ratingComment!.trim()}”',
              style: AppTextStyles.bodySmall.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(recipe.description, style: AppTextStyles.body),
          if (recipe.hashtagsLine.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              recipe.hashtagsLine,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('Servings', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              IconButton(
                onPressed: _servings <= 1
                    ? null
                    : () => setState(() => _servings -= 1),
                icon: const Icon(Icons.remove_circle_outline),
                color: AppColors.primary,
              ),
              Text(
                '$_servings',
                style: AppTextStyles.title.copyWith(fontSize: 22),
              ),
              IconButton(
                onPressed: () => setState(() => _servings += 1),
                icon: const Icon(Icons.add_circle_outline),
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Base recipe is $baseServings serving'
                  '${baseServings == 1 ? '' : 's'}',
                  style: AppTextStyles.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Ingredients', style: AppTextStyles.subtitle),
          const SizedBox(height: 10),
          ...recipe.ingredients.map(
            (Ingredient ing) => _IngredientTile(
              ingredient: ing,
              isImperial: isImperial,
              scale: _scale,
            ),
          ),
          const SizedBox(height: 16),
          Text('Steps', style: AppTextStyles.subtitle),
          const SizedBox(height: 10),
          ...recipe.steps.map(
            (RecipeStep step) => _StepRow(
              stepNumber: step.stepNumber,
              instruction: step.instruction,
              timerMinutes: step.timerMinutes,
              imagePath: step.imagePath,
            ),
          ),
          const SizedBox(height: 20),
          RecipeCommentsSection(
            recipeId: recipe.id,
            recipeAuthorId: recipe.authorId,
            recipeTitle: recipe.title,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!_isAuthor) ...<Widget>[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _openInspired,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Fork this recipe',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CookingModeScreen(recipe: recipe),
                      ),
                    );
                    if (mounted) {
                      setState(() {});
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Start cooking mode',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({
    required this.ingredient,
    required this.isImperial,
    required this.scale,
  });

  final Ingredient ingredient;
  final bool isImperial;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final display = _displayAmountAndUnit();
    final amountText = UnitConverter.formatAmount(display.amount);
    final tip = ingredient.storeTip;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(ingredient.name, style: AppTextStyles.body),
              ),
              Text(
                '$amountText ${display.unit}',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          if (tip != null && tip.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.swapHighlightLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('💡 $tip', style: AppTextStyles.bodySmall),
            ),
          ],
        ],
      ),
    );
  }

  ({double amount, String unit}) _displayAmountAndUnit() {
    final from = ingredient.unit.toLowerCase();
    var to = from;
    if (isImperial) {
      if (from == 'g') {
        to = 'oz';
      } else if (from == 'ml') {
        to = 'cup';
      }
    } else {
      if (from == 'oz') {
        to = 'g';
      } else if (from == 'cup') {
        to = 'ml';
      }
    }
    return (
      amount: UnitConverter.convert(
            amount: ingredient.amount,
            fromUnit: from,
            toUnit: to,
          ) *
          scale,
      unit: to,
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.stepNumber,
    required this.instruction,
    required this.timerMinutes,
    required this.imagePath,
  });

  final int stepNumber;
  final String instruction;
  final int? timerMinutes;
  final String? imagePath;

  Widget _stepImage(String path) {
    return SizedBox(
      height: 120,
      width: double.infinity,
      child: JubuPhoto(url: path, fillerKey: path),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '$stepNumber',
                style: const TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(instruction, style: AppTextStyles.body),
                  if (timerMinutes != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'Timer: $timerMinutes min',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (imagePath != null) ...<Widget>[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _stepImage(imagePath!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
