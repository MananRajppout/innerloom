import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'growth_script.dart';

/// Home, Journey, and Growth. This list explains each place. Vision opens.
class GrowthScreen extends StatelessWidget {
  const GrowthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        TextButton(
          onPressed: () => context.go('/home'),
          child: Text(
            GrowthScript.home,
            style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Text(
          GrowthScript.title,
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xl),
        TextButton(
          onPressed: () => context.push('/vision'),
          child: Text(
            GrowthScript.vision,
            style: text.bodyLarge?.copyWith(color: AppColors.textPrimary),
          ),
        ),
        Text(
          GrowthScript.visionLine,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        _quiet(text, GrowthScript.mirror, GrowthScript.mirrorLine),
        _quiet(text, GrowthScript.perspective, GrowthScript.perspectiveLine),
        _quiet(text, GrowthScript.coaching, GrowthScript.coachingLine),
        TextButton(
          onPressed: () => context.push('/letters'),
          child: Text(
            GrowthScript.letters,
            style: text.bodyLarge?.copyWith(color: AppColors.textPrimary),
          ),
        ),
        Text(
          GrowthScript.lettersLine,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _quiet(TextTheme text, String title, String line) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: AppColors.textTertiary),
          ),
          Text(
            line,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}
