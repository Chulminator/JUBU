import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/user_provider.dart';

/// Equip one unlocked title via a wheel picker (opened from Settings).
class TitleBadgeScreen extends StatefulWidget {
  const TitleBadgeScreen({super.key});

  @override
  State<TitleBadgeScreen> createState() => _TitleBadgeScreenState();
}

class _TitleBadgeScreenState extends State<TitleBadgeScreen> {
  late final FixedExtentScrollController _wheel;
  late final List<String?> _options;
  late int _index;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<UserProvider>().currentUser;
    final List<String> badges = List<String>.from(user.titleBadges)..sort();
    _options = <String?>[null, ...badges];
    final int found = _options.indexWhere((String? o) => o == user.equippedTitle);
    _index = found >= 0 ? found : 0;
    _wheel = FixedExtentScrollController(initialItem: _index);
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    final bool saved = await context
        .read<UserProvider>()
        .setEquippedTitle(_options[_index]);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save your profile.')),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final String? selected = _options[_index];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Title badge'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Spin to choose the title shown next to @${user.username}.',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 20),
              Text('Preview', style: AppTextStyles.subtitle),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surfaceMuted),
                ),
                child: Row(
                  children: <Widget>[
                    Text(
                      '@${user.username}',
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (selected != null) ...<Widget>[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          selected,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(
                _options.length <= 1
                    ? 'Unlocked'
                    : 'Unlocked (${_options.length - 1})',
                style: AppTextStyles.subtitle,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CupertinoPicker(
                      scrollController: _wheel,
                      itemExtent: 44,
                      magnification: 1.12,
                      useMagnifier: true,
                      squeeze: 1.1,
                      backgroundColor: AppColors.cardBackground,
                      onSelectedItemChanged: (int i) {
                        setState(() => _index = i);
                      },
                      children: _options.map((String? option) {
                        final bool none = option == null;
                        return Center(
                          child: Text(
                            none ? 'None' : option,
                            style: AppTextStyles.body.copyWith(
                              fontWeight: FontWeight.w600,
                              color: none
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
              if (_options.length <= 1) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  'Cook, rate, and follow to unlock more titles.',
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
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
                    : const Text(
                        'Equip',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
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
