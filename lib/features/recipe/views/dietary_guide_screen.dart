import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../models/dietary_flags.dart';

/// Explains each dietary flag and shows a strong non-medical disclaimer.
class DietaryGuideScreen extends StatelessWidget {
  const DietaryGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Dietary tags'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.swapHighlightLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.swapHighlight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Not medical or allergy advice',
                  style: AppTextStyles.subtitle.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  DietaryDisclaimer.guideIntro,
                  style: AppTextStyles.bodySmall,
                ),
                const SizedBox(height: 10),
                Text(
                  DietaryDisclaimer.guideLegal,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('What each tag means', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Text(
            'Tags appear when the keyword scanner finds no conflicting '
            'ingredient words. Explore filters require every selected tag.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 12),
          ...DietaryFlagKind.values.map(
            (DietaryFlagKind kind) {
              final DietaryFlagInfo info = kind.info;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(info.label, style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w600,
                        )),
                        const SizedBox(height: 6),
                        Text(info.meaning, style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
