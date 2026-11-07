import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';

enum GuestAccountFeature { profile, ranking, community }

/// Contextual signup at account entry points; ordinary learning stays clear.
class GuestAccountCard extends StatelessWidget {
  const GuestAccountCard({
    this.feature = GuestAccountFeature.profile,
    this.compact = false,
    super.key,
  });

  final GuestAccountFeature feature;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (icon, heading, description, benefits) = switch (feature) {
      GuestAccountFeature.profile => (
        Icons.person_outline_rounded,
        'Simpan kemajuan anda',
        'Daftar untuk menyimpan pembelajaran dalam akaun dan mengaksesnya pada peranti lain.',
        const [
          'Pindahkan kuiz, keputusan dan Buku Kesilapan',
          'Lengkapkan profil dengan nama, avatar dan foto',
        ],
      ),
      GuestAccountFeature.ranking => (
        Icons.emoji_events_outlined,
        'Sertai ranking pembelajaran',
        'Gunakan akaun untuk melihat ranking dan memilih sama ada anda mahu menyertainya.',
        const [
          'Ikuti kedudukan mingguan dan bulanan',
          'Kawal penyertaan dan profil yang dikongsi',
        ],
      ),
      GuestAccountFeature.community => (
        Icons.shield_outlined,
        'Urus keselamatan komuniti',
        'Log masuk untuk mengurus laporan dan sekatan yang berkaitan dengan akaun anda.',
        const [
          'Lapor foto atau profil yang tidak sesuai',
          'Urus senarai pengguna yang disekat',
        ],
      ),
    };
    return Container(
      key: const Key('guest-account-card'),
      width: double.infinity,
      padding: AppSpacing.largeCardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.extraLarge,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.softBlue,
              borderRadius: AppRadius.large,
            ),
            child: Icon(icon, color: AppColors.primary, size: 28),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(heading, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final benefit in compact ? const <String>[] : benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(benefit, style: textTheme.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => context.pushNamed(RouteNames.register),
              child: const Text('Daftar akaun'),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => context.pushNamed(RouteNames.login),
              child: const Text('Sudah ada akaun? Log masuk'),
            ),
          ),
          const Divider(height: AppSpacing.xl),
          Text(
            feature == GuestAccountFeature.ranking
                ? 'XP latihan tanpa akaun kekal sebagai kemajuan peribadi. Ranking menggunakan XP kuiz dalam akaun.'
                : 'Pembelajaran anda kekal pada telefon ini sehingga dipindahkan. Elakkan memadam data aplikasi atau menyahpasang sebelum pemindahan.',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
