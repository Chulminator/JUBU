import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/jubu_photo.dart';
import '../../auth/providers/user_provider.dart';
import '../models/recipe_model.dart';
import '../services/recipe_service.dart';
import 'recipe_detail_screen.dart';

/// Public forks of one recipe. Private forks stay on My Log only.
class RecipeVersionsScreen extends StatefulWidget {
  const RecipeVersionsScreen({super.key, required this.parent});

  final RecipeModel parent;

  @override
  State<RecipeVersionsScreen> createState() => _RecipeVersionsScreenState();
}

class _RecipeVersionsScreenState extends State<RecipeVersionsScreen> {
  bool _loading = true;
  List<RecipeModel> _forks = const <RecipeModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<RecipeModel> forks = const <RecipeModel>[];
    try {
      forks = await RecipeService.instance.getPublicForks(widget.parent.id);
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() {
      _forks = forks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Set<String> blocked =
        context.watch<UserProvider>().currentUser.blockedUids.toSet();
    final List<RecipeModel> visible = _forks
        .where((RecipeModel recipe) => !blocked.contains(recipe.authorId))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Versions'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : visible.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No public versions yet.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final RecipeModel recipe = visible[index];
                    final String handle = recipe.username.trim().isEmpty
                        ? 'cook'
                        : recipe.username.trim();
                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 56,
                          height: 56,
                          child: JubuPhoto(
                            url: recipe.imageUrl,
                            fillerKey: recipe.id,
                          ),
                        ),
                      ),
                      title: Text(
                        recipe.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body,
                      ),
                      subtitle: Text(
                        '@$handle',
                        style: AppTextStyles.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RecipeDetailScreen(recipe: recipe),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
