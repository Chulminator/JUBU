import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/views/title_badge_unlock_screen.dart';
import '../models/dietary_flags.dart';
import '../models/recipe_model.dart';
import '../services/recipe_service.dart';
import '../services/storage_service.dart';

/// Feed-sized JPEG. Longest side is 1080px, same idea as an Instagram post.
Future<XFile?> _pickFeedPhoto(ImagePicker picker) {
  return picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 1080,
    maxHeight: 1080,
    imageQuality: 80,
  );
}

/// Create / edit form. Prefill via [existing] (edit) or [inspiredBy] (reference).
class CreateRecipeScreen extends StatefulWidget {
  const CreateRecipeScreen({
    super.key,
    this.existing,
    this.inspiredBy,
  }) : assert(
          existing == null || inspiredBy == null,
          'Use either existing or inspiredBy, not both',
        );

  /// Edit an owned recipe (same Firestore id).
  final RecipeModel? existing;

  /// Prefill from another cook's recipe; saves with [RecipeModel.parentRecipeId].
  final RecipeModel? inspiredBy;

  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _prepTime = TextEditingController(text: '10');
  final TextEditingController _cookTime = TextEditingController(text: '20');
  final TextEditingController _servings = TextEditingController(text: '2');
  final TextEditingController _hashtags = TextEditingController(text: '#');

  /// Local gallery pick. When null, [_coverRemoteUrl] may still show a URL.
  String? _coverLocalPath;
  String? _coverRemoteUrl;

  final List<_IngredientDraft> _ingredients = <_IngredientDraft>[];
  final List<_StepDraft> _steps = <_StepDraft>[];

  RecipeDifficulty _difficulty = RecipeDifficulty.medium;
  bool _saving = false;
  bool _isPublic = true;

  static const String _fallbackImage =
      'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80';

  bool get _isEditing => widget.existing != null;
  bool get _isInspired => widget.inspiredBy != null;

  static bool _isRemoteUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  static bool _isLocalFilePath(String path) {
    if (_isRemoteUrl(path)) {
      return false;
    }
    return path.startsWith('/') || path.contains(':\\') || path.contains(':/');
  }

  @override
  void initState() {
    super.initState();
    final RecipeModel? source = widget.existing ?? widget.inspiredBy;
    if (widget.inspiredBy != null) {
      _isPublic = false;
    } else if (widget.existing != null) {
      _isPublic = widget.existing!.isPublic;
    }
    if (source != null) {
      _prefill(source, inspired: widget.inspiredBy != null);
    } else {
      _ingredients.add(_IngredientDraft());
      _steps.add(_StepDraft());
    }
  }

  void _prefill(RecipeModel source, {required bool inspired}) {
    _title.text = inspired ? source.title : source.title;
    _description.text = source.description;
    final int prep = source.prepTimeMinutes;
    final int cook = source.cookTimeMinutes > 0
        ? source.cookTimeMinutes
        : source.cookingTimeMinutes;
    _prepTime.text = '${prep < 0 ? 0 : prep}';
    _cookTime.text = '${cook < 0 ? 0 : cook}';
    _difficulty = source.difficulty;
    _servings.text = '${source.servings < 1 ? 2 : source.servings}';
    _hashtags.text = source.hashtagsLine.isEmpty ? '#' : source.hashtagsLine;
    if (source.imageUrl.trim().isNotEmpty) {
      if (_isRemoteUrl(source.imageUrl) || !_isLocalFilePath(source.imageUrl)) {
        _coverRemoteUrl = source.imageUrl;
      } else {
        _coverLocalPath = source.imageUrl;
      }
    }
    for (final Ingredient ing in source.ingredients) {
      final _IngredientDraft row = _IngredientDraft();
      row.name.text = ing.name;
      row.amount.text = ing.amount.toString();
      row.unit.text = ing.unit;
      if (ing.storeTip != null && ing.storeTip!.trim().isNotEmpty) {
        row.storeTipExpanded = true;
        row.storeTip.text = ing.storeTip!;
      }
      _ingredients.add(row);
    }
    if (_ingredients.isEmpty) {
      _ingredients.add(_IngredientDraft());
    }
    for (final RecipeStep step in source.steps) {
      final _StepDraft row = _StepDraft();
      row.instruction.text = step.instruction;
      if (step.timerMinutes != null) {
        row.timerMinutes.text = '${step.timerMinutes}';
        row.extrasExpanded = true;
      }
      if (step.imagePath != null && step.imagePath!.trim().isNotEmpty) {
        row.imagePath = step.imagePath;
        row.extrasExpanded = true;
      }
      _steps.add(row);
    }
    if (_steps.isEmpty) {
      _steps.add(_StepDraft());
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _prepTime.dispose();
    _cookTime.dispose();
    _servings.dispose();
    _hashtags.dispose();
    for (final row in _ingredients) {
      row.dispose();
    }
    for (final row in _steps) {
      row.dispose();
    }
    super.dispose();
  }

  String _formatHashtagInput(String raw) {
    if (raw.isEmpty) {
      return '#';
    }
    final bool endsWithSpace = raw.endsWith(' ');
    final List<String> parts = raw
        .trimRight()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .map((String p) {
          final String clean =
              p.replaceFirst(RegExp(r'^#+'), '').replaceAll('#', '');
          return clean.isEmpty ? '#' : '#$clean';
        })
        .toList();
    if (parts.isEmpty) {
      return endsWithSpace ? '# #' : '#';
    }
    final String joined = parts.join(' ');
    return endsWithSpace ? '$joined #' : joined;
  }

  void _onHashtagsChanged(String value) {
    final String formatted = _formatHashtagInput(value);
    if (formatted == value) {
      return;
    }
    _hashtags.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  InputDecoration _field(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.cardBackground,
      labelStyle: AppTextStyles.bodySmall,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  Future<void> _pickCoverImage() async {
    final file = await _pickFeedPhoto(_picker);
    if (file != null) {
      setState(() {
        _coverLocalPath = file.path;
        _coverRemoteUrl = null;
      });
    }
  }

  Widget _coverPreview() {
    if (_coverLocalPath != null) {
      return Image.file(
        File(_coverLocalPath!),
        fit: BoxFit.cover,
        width: double.infinity,
      );
    }
    if (_coverRemoteUrl != null && _coverRemoteUrl!.trim().isNotEmpty) {
      return Image.network(
        _coverRemoteUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (BuildContext context, Object error, StackTrace? st) =>
            const Center(
          child: Icon(Icons.broken_image_outlined, size: 36),
        ),
      );
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.photo_library_outlined,
            color: AppColors.textSecondary,
            size: 36,
          ),
          SizedBox(height: 8),
          Text('Pick from gallery', style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) {
      return;
    }

    final ingredients = <Ingredient>[];
    for (final row in _ingredients) {
      final name = row.name.text.trim();
      if (name.isEmpty) {
        continue;
      }
      ingredients.add(
        Ingredient(
          name: name,
          amount: double.tryParse(row.amount.text.trim()) ?? 0,
          unit: row.unit.text.trim().isEmpty ? 'g' : row.unit.text.trim(),
          storeTip: row.storeTipExpanded && row.storeTip.text.trim().isNotEmpty
              ? row.storeTip.text.trim()
              : null,
        ),
      );
    }

    final steps = <RecipeStep>[];
    var stepNumber = 1;
    for (final row in _steps) {
      final instruction = row.instruction.text.trim();
      if (instruction.isEmpty) {
        continue;
      }
      final timerRaw = row.timerMinutes.text.trim();
      steps.add(
        RecipeStep(
          stepNumber: stepNumber,
          instruction: instruction,
          timerMinutes: timerRaw.isEmpty ? null : int.tryParse(timerRaw),
          imagePath: row.imagePath,
        ),
      );
      stepNumber += 1;
    }

    if (ingredients.isEmpty || steps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one ingredient and one step.'),
        ),
      );
      return;
    }

    final tags = _hashtags.text
        .split(RegExp(r'\s+'))
        .map((String s) => s.trim().replaceFirst(RegExp(r'^#+'), ''))
        .map((String s) => s.replaceAll(RegExp(r'\s+'), ''))
        .where((String s) => s.isNotEmpty)
        .toList();

    final user = context.read<UserProvider>().currentUser;
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in before saving a recipe.')),
      );
      return;
    }

    setState(() => _saving = true);

    String coverUrl = _coverRemoteUrl ?? _fallbackImage;
    final List<RecipeStep> uploadedSteps = <RecipeStep>[];

    try {
      if (_coverLocalPath != null && _isLocalFilePath(_coverLocalPath!)) {
        coverUrl = await StorageService.instance.uploadRecipeFile(
          uid: uid,
          localPath: _coverLocalPath!,
          folder: 'covers',
        );
      }
      for (final RecipeStep step in steps) {
        String? stepImage = step.imagePath;
        if (stepImage != null &&
            stepImage.trim().isNotEmpty &&
            _isLocalFilePath(stepImage)) {
          stepImage = await StorageService.instance.uploadRecipeFile(
            uid: uid,
            localPath: stepImage,
            folder: 'steps',
          );
        }
        uploadedSteps.add(
          RecipeStep(
            stepNumber: step.stepNumber,
            instruction: step.instruction,
            timerMinutes: step.timerMinutes,
            imagePath: stepImage,
          ),
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Photo upload failed: $e', maxLines: 6),
          duration: const Duration(seconds: 8),
        ),
      );
      return;
    }

    final int prepMins = int.tryParse(_prepTime.text.trim()) ?? 0;
    final int cookMins = int.tryParse(_cookTime.text.trim()) ?? 0;
    final DietaryFlags flags = DietaryFlagDetector.fromIngredients(
      ingredients.map((Ingredient i) => i.name),
    );

    final RecipeModel? existing = widget.existing;
    final RecipeModel recipe = RecipeModel(
      id: existing?.id ?? 'local',
      title: _title.text.trim(),
      description: _description.text.trim(),
      authorId: uid,
      username: user.username,
      authorTitle: user.equippedTitle,
      imageUrl: coverUrl,
      prepTimeMinutes: prepMins,
      cookTimeMinutes: cookMins,
      cookingTimeMinutes: prepMins + cookMins,
      difficulty: _difficulty,
      dietaryFlags: flags,
      systemTags: flags.toSystemTags(),
      ingredients: ingredients,
      steps: uploadedSteps,
      satisfactionScore: existing?.satisfactionScore ?? 5.0,
      hashtags: tags,
      cookNote: existing?.cookNote,
      ratingComment: existing?.ratingComment,
      parentRecipeId: existing?.parentRecipeId ?? widget.inspiredBy?.id,
      remixCount: existing?.remixCount ?? 0,
      isPublic: _isPublic,
      servings: int.tryParse(_servings.text.trim()) ?? 2,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    try {
      if (_isEditing) {
        await RecipeService.instance.updateRecipe(recipe);
      } else if (_isInspired) {
        await RecipeService.instance.addRecipeInspired(recipe);
      } else {
        await RecipeService.instance.addRecipe(recipe);
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save. Check your connection and try again.'),
        ),
      );
      return;
    }

    if (!mounted) {
      return;
    }

    if (!_isEditing) {
      final String? unlocked =
          await context.read<UserProvider>().onRecipePublished();
      if (!mounted) {
        return;
      }
      if (unlocked != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TitleBadgeUnlockScreen(badgeName: unlocked),
          ),
        );
      }
    }

    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(recipe);
  }

  String get _appBarTitle {
    if (_isEditing) {
      return 'Edit recipe';
    }
    if (_isInspired) {
      return 'Your version';
    }
    return 'New recipe';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: Text(_appBarTitle),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            if (_isInspired) ...<Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Inspired by @${widget.inspiredBy!.username}. '
                  'This version starts private. Change photos, steps, and '
                  'amounts — then save as yours.',
                  style: AppTextStyles.bodySmall,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text('Who can see this', style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: const Text('Private'),
                  selected: !_isPublic,
                  selectedColor: AppColors.secondaryLight,
                  onSelected: (_) => setState(() => _isPublic = false),
                ),
                ChoiceChip(
                  label: const Text('Public'),
                  selected: _isPublic,
                  selectedColor: AppColors.secondaryLight,
                  onSelected: (_) => setState(() => _isPublic = true),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _isPublic
                  ? 'Anyone signed in can see this recipe.'
                  : 'Only you can see this recipe.',
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Cover photo', style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickCoverImage,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: _coverPreview(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              style: AppTextStyles.body,
              decoration: _field('Title'),
              validator: (String? v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextFormField(
                    controller: _prepTime,
                    style: AppTextStyles.body,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: _field('Prep (min)'),
                    validator: (String? v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _cookTime,
                    style: AppTextStyles.body,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: _field('Cook (min)'),
                    validator: (String? v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Difficulty', style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: RecipeDifficulty.values.map((RecipeDifficulty d) {
                final bool selected = _difficulty == d;
                return ChoiceChip(
                  label: Text(d.label),
                  selected: selected,
                  selectedColor: AppColors.secondaryLight,
                  onSelected: (_) => setState(() => _difficulty = d),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _servings,
              style: AppTextStyles.body,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: _field('Servings'),
            ),
            const SizedBox(height: 8),
            Text(
              DietaryDisclaimer.createNote,
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _description,
              style: AppTextStyles.body,
              maxLines: 4,
              decoration: _field('Description'),
              validator: (String? v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a description' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _hashtags,
              style: AppTextStyles.body,
              decoration: _field('Hashtags', hint: '#tag #another'),
              onChanged: _onHashtagsChanged,
            ),
            const SizedBox(height: 20),
            Text('Ingredients', style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            ...List<Widget>.generate(_ingredients.length, (int i) {
              return _IngredientCard(
                index: i,
                draft: _ingredients[i],
                decoration: _field,
                canRemove: _ingredients.length > 1,
                onRemove: () {
                  setState(() {
                    _ingredients[i].dispose();
                    _ingredients.removeAt(i);
                  });
                },
                onChanged: () => setState(() {}),
              );
            }),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _ingredients.add(_IngredientDraft())),
              icon: const Icon(Icons.add),
              label: const Text('Add ingredient'),
            ),
            const SizedBox(height: 12),
            Text('Steps', style: AppTextStyles.subtitle),
            const SizedBox(height: 8),
            ...List<Widget>.generate(_steps.length, (int i) {
              return _StepCard(
                stepNumber: i + 1,
                draft: _steps[i],
                decoration: _field,
                canRemove: _steps.length > 1,
                onRemove: () {
                  setState(() {
                    _steps[i].dispose();
                    _steps.removeAt(i);
                  });
                },
                onChanged: () => setState(() {}),
                picker: _picker,
              );
            }),
            TextButton.icon(
              onPressed: () => setState(() => _steps.add(_StepDraft())),
              icon: const Icon(Icons.add),
              label: const Text('Add step'),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  disabledBackgroundColor: AppColors.primaryLight,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                    : Text(
                        _isEditing ? 'Save changes' : 'Save recipe',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IngredientDraft {
  final TextEditingController name = TextEditingController();
  final TextEditingController amount = TextEditingController(text: '1');
  final TextEditingController unit = TextEditingController(text: 'g');
  final TextEditingController storeTip = TextEditingController();
  bool storeTipExpanded = false;

  void dispose() {
    name.dispose();
    amount.dispose();
    unit.dispose();
    storeTip.dispose();
  }
}

class _StepDraft {
  final TextEditingController instruction = TextEditingController();
  final TextEditingController timerMinutes = TextEditingController();
  String? imagePath;
  bool extrasExpanded = false;

  void dispose() {
    instruction.dispose();
    timerMinutes.dispose();
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    required this.index,
    required this.draft,
    required this.decoration,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  final int index;
  final _IngredientDraft draft;
  final InputDecoration Function(String label, {String? hint}) decoration;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceMuted),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('Ingredient ${index + 1}', style: AppTextStyles.bodySmall),
              const Spacer(),
              if (canRemove)
                IconButton(
                  icon:
                      const Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: onRemove,
                ),
            ],
          ),
          TextFormField(
            controller: draft.name,
            style: AppTextStyles.body,
            decoration: decoration('Name'),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TextFormField(
                  controller: draft.amount,
                  style: AppTextStyles.body,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: decoration('Amount'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: draft.unit,
                  style: AppTextStyles.body,
                  decoration: decoration('Unit', hint: 'g / ml / tbsp'),
                ),
              ),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: draft.storeTipExpanded,
            onExpansionChanged: (bool open) {
              draft.storeTipExpanded = open;
              onChanged();
            },
            tilePadding: EdgeInsets.zero,
            title: Text('Store tip (optional)', style: AppTextStyles.bodySmall),
            children: <Widget>[
              TextFormField(
                controller: draft.storeTip,
                style: AppTextStyles.body,
                decoration: decoration(
                  'Aisle tip',
                  hint: "Trader Joe's Spice aisle",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.stepNumber,
    required this.draft,
    required this.decoration,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
    required this.picker,
  });

  final int stepNumber;
  final _StepDraft draft;
  final InputDecoration Function(String label, {String? hint}) decoration;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;
  final ImagePicker picker;

  Future<void> _pickPhoto() async {
    final file = await _pickFeedPhoto(picker);
    if (file != null) {
      draft.imagePath = file.path;
      onChanged();
    }
  }

  Widget _stepImage() {
    final String path = draft.imagePath!;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        height: 120,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? st) =>
            const SizedBox(
          height: 120,
          child: Center(child: Icon(Icons.broken_image_outlined)),
        ),
      );
    }
    return Image.file(
      File(path),
      height: 120,
      width: double.infinity,
      fit: BoxFit.cover,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceMuted),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('Step $stepNumber', style: AppTextStyles.bodySmall),
              const Spacer(),
              if (canRemove)
                IconButton(
                  icon:
                      const Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: onRemove,
                ),
            ],
          ),
          TextFormField(
            controller: draft.instruction,
            style: AppTextStyles.body,
            maxLines: 3,
            decoration: decoration('Instruction'),
          ),
          ExpansionTile(
            initiallyExpanded: draft.extrasExpanded,
            onExpansionChanged: (bool open) {
              draft.extrasExpanded = open;
              onChanged();
            },
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Timer & photo (optional)',
              style: AppTextStyles.bodySmall,
            ),
            children: <Widget>[
              TextFormField(
                controller: draft.timerMinutes,
                style: AppTextStyles.body,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: decoration('Timer (minutes)'),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _pickPhoto,
                  icon: const Icon(Icons.photo_outlined),
                  label: Text(
                    draft.imagePath == null
                        ? 'Add step photo'
                        : 'Change step photo',
                  ),
                ),
              ),
              if (draft.imagePath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _stepImage(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
