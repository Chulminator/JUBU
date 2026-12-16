import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../recipe/models/dietary_flags.dart';
import '../../recipe/views/dietary_guide_screen.dart';

/// Short Privacy & Terms notice (not a substitute for counsel-reviewed ToS).
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Privacy & Terms'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: <Widget>[
          Text('Terms of use (summary)', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Text(
            'JUBU is a cook diary and recipe-sharing app. You are responsible '
            'for the recipes, tips, and photos you post. Do not post content '
            'that is illegal, harassing, or deliberately misleading. We may '
            'remove content or restrict accounts that break these rules.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 20),
          Text('Privacy (summary)', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Text(
            'We store your account profile, recipes, follows, messages, and '
            'optional push token in Firebase so the app can work. You can '
            'deactivate your account from Settings. Your recipes become '
            'private immediately and are deleted after 30 days. Do not share '
            'secrets or sensitive medical data in public posts.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 20),
          Text('Dietary tags & health', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Text(
            DietaryDisclaimer.guideLegal,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DietaryGuideScreen(),
                ),
              );
            },
            child: const Text('Open dietary tags guide'),
          ),
          const SizedBox(height: 20),
          Text('Reports & blocks', style: AppTextStyles.subtitle),
          const SizedBox(height: 8),
          Text(
            'You can block a cook or report a profile/post from their page or '
            'a recipe. Blocks hide that cook from your feeds, stop messages '
            'in both directions, and remove any follow between you. Unblock '
            'does not follow them again. Recover anytime via Settings → '
            'Blocked cooks, or Unblock on their profile. '
            'Reports are stored for review, cannot be withdrawn in-app, and '
            'are not a guarantee of action.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 20),
          Text(
            'This page is a product notice for transparency while JUBU is in '
            'active development. It is not formal legal advice.',
            style: AppTextStyles.bodySmall.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
