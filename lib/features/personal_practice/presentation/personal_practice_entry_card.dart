import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';

class PersonalPracticeEntryCard extends StatelessWidget {
  const PersonalPracticeEntryCard({super.key});
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.softBlue,
    borderRadius: AppRadius.large,
    child: InkWell(
      borderRadius: AppRadius.large,
      onTap: () => context.pushNamed(RouteNames.personalPractice),
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            const Icon(
              Icons.psychology_outlined,
              color: AppColors.primary,
              size: 28,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latihan Peribadi',
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: AppColors.primary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Fahami kesilapan dan latih konsep graf Semester 2.',
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ],
        ),
      ),
    ),
  );
}
