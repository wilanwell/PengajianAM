import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_spacing.dart';

/// Presentation components shared by the essay guide and its three tasks.
class EssayIntroCard extends StatelessWidget {
  const EssayIntroCard({required this.semester, super.key});
  final int semester;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: AppSpacing.largeCardPadding,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: AppRadius.extraLarge,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: AppColors.accentGold),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'BAHAGIAN C · SEMESTER $semester',
                  style: text.labelSmall?.copyWith(
                    color: AppColors.textOnPrimary,
                    letterSpacing: .7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Rangka dahulu,\njawab dengan terarah.',
            style: text.headlineMedium?.copyWith(
              color: AppColors.textOnPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Fahami kehendak soalan, tentukan agihan dan pilih isi yang relevan.',
            style: text.bodyMedium?.copyWith(color: AppColors.textOnPrimary),
          ),
        ],
      ),
    );
  }
}

class EssayProgressCard extends StatelessWidget {
  const EssayProgressCard({
    required this.completed,
    required this.total,
    required this.actionLabel,
    this.nextTitle,
    this.onStart,
    super.key,
  });
  final int completed, total;
  final String? nextTitle;
  final String actionLabel;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return EssaySurface(
      child: Padding(
        padding: AppSpacing.largeCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text('Kemajuan latihan', style: text.titleMedium),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Icon(
                  Icons.auto_stories_outlined,
                  color: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '$completed daripada $total esei selesai',
              style: text.bodyMedium?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              container: true,
              child: ClipRRect(
                borderRadius: AppRadius.fullyRounded,
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : completed / total,
                  minHeight: 6,
                  backgroundColor: AppColors.softBlue,
                  color: AppColors.actionBlue,
                  semanticsLabel: 'Esei selesai: $completed daripada $total',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (nextTitle != null) ...[
              Text(
                'LATIHAN SETERUSNYA',
                style: text.labelSmall?.copyWith(
                  color: AppColors.secondaryText,
                  letterSpacing: .6,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(nextTitle!, style: text.titleLarge),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                label: Text(actionLabel),
              ),
            ] else ...[
              Text('Semua latihan selesai', style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'Buka semula mana-mana esei di bawah untuk menyemak rangka atau mencuba lagi.',
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            const EssayIconNote(
              icon: Icons.save_outlined,
              text:
                  'Disimpan pada peranti ini. Keluar dan sambung bila-bila masa.',
            ),
          ],
        ),
      ),
    );
  }
}

class EssayGuideCard extends StatelessWidget {
  const EssayGuideCard({required this.ideaWord, super.key});
  final String ideaWord;

  @override
  Widget build(BuildContext context) => EssaySurface(
    child: ExpansionTile(
      tilePadding: AppSpacing.cardPadding,
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      shape: const Border(),
      collapsedShape: const Border(),
      leading: const Icon(Icons.info_outline_rounded, color: AppColors.primary),
      title: Text(
        'Panduan latihan',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: const Text('3 langkah · 2 percubaan setiap langkah'),
      children: [
        const EssayGuideStep(
          number: '1',
          title: 'Kenal pasti kehendak',
          description: 'Tandakan semua perkara yang diminta dalam soalan.',
        ),
        const EssayGuideStep(
          number: '2',
          title: 'Tentukan agihan isi',
          description: 'Pilih agihan yang menepati fokus dan kata tugas.',
        ),
        EssayGuideStep(
          number: '3',
          title: 'Bina rangka isi',
          description:
              'Letakkan $ideaWord isi berlainan dalam kumpulan yang sesuai.',
        ),
        const Divider(height: AppSpacing.xl),
        const Text(
          'Ubah pilihan sebelum menekan Semak. Jika jawapan pertama salah, baca petunjuk dan cuba lagi. Selepas percubaan kedua, pembetulan diberikan sebelum anda meneruskan.',
        ),
      ],
    ),
  );
}

class EssayGuideStep extends StatelessWidget {
  const EssayGuideStep({
    required this.number,
    required this.title,
    required this.description,
    super.key,
  });
  final String number, title, description;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EssayNumber(number: number),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xxs),
              Text(description, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    ),
  );
}

class EssayStepProgress extends StatelessWidget {
  const EssayStepProgress({required this.step, super.key});
  final int step;

  @override
  Widget build(BuildContext context) => Semantics(
    label: step == 3
        ? 'Tiga langkah selesai'
        : 'Langkah ${step + 1} daripada 3',
    child: ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  color: i <= step ? AppColors.actionBlue : AppColors.border,
                ),
              ),
            EssayNumber(
              number: '${i + 1}',
              complete: i < step,
              active: i == step,
            ),
          ],
          const SizedBox(width: AppSpacing.md),
          Text(
            step == 3 ? 'Selesai' : '${step + 1} / 3',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.secondaryText),
          ),
        ],
      ),
    ),
  );
}

class EssayNumber extends StatelessWidget {
  const EssayNumber({
    required this.number,
    this.active = false,
    this.complete = false,
    super.key,
  });
  final String number;
  final bool active, complete;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
    padding: const EdgeInsets.all(AppSpacing.xxs),
    decoration: BoxDecoration(
      color: active || complete ? AppColors.primary : AppColors.softBlue,
      borderRadius: AppRadius.small,
    ),
    alignment: Alignment.center,
    child: complete
        ? const Icon(
            Icons.check_rounded,
            size: 20,
            color: AppColors.textOnPrimary,
          )
        : Text(
            number,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: active ? AppColors.textOnPrimary : AppColors.primary,
            ),
          ),
  );
}

class EssaySurface extends StatelessWidget {
  const EssaySurface({required this.child, this.selected = false, super.key});
  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: selected ? AppColors.softBlue : AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.large,
      side: BorderSide(
        color: selected ? AppColors.actionBlue : AppColors.border,
        width: selected ? 1.5 : 1,
      ),
    ),
    child: child,
  );
}

class EssayIconNote extends StatelessWidget {
  const EssayIconNote({required this.icon, required this.text, super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 16, color: AppColors.secondaryText),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
        ),
      ),
    ],
  );
}
