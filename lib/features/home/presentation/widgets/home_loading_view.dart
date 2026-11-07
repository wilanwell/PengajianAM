import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';

/// Shows the dashboard's structure without inventing profile or progress values.
class HomeLoadingView extends StatelessWidget {
  const HomeLoadingView({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Memuatkan dashboard anda',
    liveRegion: true,
    child: ExcludeSemantics(
      child: ListView(
        key: const Key('home-loading-view'),
        padding: AppSpacing.screenPadding,
        children: [
          Text(
            'Memuatkan dashboard…',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
          ),
          const SizedBox(height: AppSpacing.xs),
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: AppSpacing.lg),
          const Row(
            children: [
              _Placeholder(width: 64, height: 64, circle: true),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Placeholder(width: 160, height: 20),
                    SizedBox(height: AppSpacing.sm),
                    _Placeholder(width: 110, height: 12),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            key: const Key('home-skeleton-overview'),
            padding: AppSpacing.largeCardPadding,
            decoration: const BoxDecoration(
              color: AppColors.softBlue,
              borderRadius: AppRadius.extraLarge,
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Placeholder(width: 180, height: 22),
                SizedBox(height: AppSpacing.sm),
                _Placeholder(width: 120, height: 12),
                SizedBox(height: AppSpacing.xl),
                _Placeholder(width: 150, height: 16),
                SizedBox(height: AppSpacing.sm),
                _Placeholder(width: double.infinity, height: 12),
                SizedBox(height: AppSpacing.lg),
                _Placeholder(width: double.infinity, height: 8),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Ringkasan Prestasi',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          const _PlaceholderGrid(),
          const SizedBox(height: AppSpacing.lg),
          Text('Akses Pantas', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          const _PlaceholderGrid(),
        ],
      ),
    ),
  );
}

class _PlaceholderGrid extends StatelessWidget {
  const _PlaceholderGrid();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth < 360
          ? constraints.maxWidth
          : (constraints.maxWidth - AppSpacing.sm) / 2;
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (var index = 0; index < 4; index++)
            Container(
              width: width,
              padding: AppSpacing.cardPadding,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadius.large,
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  _Placeholder(width: 40, height: 40),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Placeholder(width: 60, height: 20),
                        SizedBox(height: AppSpacing.xs),
                        _Placeholder(width: 100, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.width,
    required this.height,
    this.circle = false,
  });
  final double width;
  final double height;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.border,
      borderRadius: circle ? BorderRadius.circular(100) : AppRadius.medium,
    ),
  );
}
