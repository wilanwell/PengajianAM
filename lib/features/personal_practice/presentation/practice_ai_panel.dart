import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../authentication/presentation/controllers/auth_session_controller.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../quiz/domain/entities/quiz_question.dart';
import '../data/practice_ai_service.dart';

class PracticeAiPanel extends ConsumerStatefulWidget {
  const PracticeAiPanel({
    required this.question,
    required this.selectedAnswer,
    super.key,
  });
  final QuizQuestion question;
  final String selectedAnswer;
  @override
  ConsumerState<PracticeAiPanel> createState() => _PracticeAiPanelState();
}

class _PracticeAiPanelState extends ConsumerState<PracticeAiPanel> {
  bool _busy = false;
  PracticeAiResult? _result;
  String? _resultOwner;
  Future<void> _ask(String version, String user) async {
    if (_busy) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kenal pasti petunjuk dengan AI'),
        content: const Text(
          'Teks soalan dan pilihan jawapan dihantar kepada OpenAI melalui pelayan aplikasi. Nama, e-mel dan sejarah pembelajaran tidak dihantar. AI boleh tersilap; bandingkan petunjuk dengan penerangan dalam aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Teruskan'),
          ),
        ],
      ),
    );
    if (!mounted ||
        accepted != true ||
        ref.read(guestModeProvider) ||
        !ref.read(practiceAiPilotUsersProvider).contains(user) ||
        ref.read(authSessionRepositoryProvider).currentSession?.userId !=
            user) {
      return;
    }
    setState(() => _busy = true);
    final result = await ref
        .read(practiceAiServiceProvider)
        .explain(widget.question, widget.selectedAnswer, version);
    if (!mounted) return;
    final same =
        !ref.read(guestModeProvider) &&
        ref.read(authSessionRepositoryProvider).currentSession?.userId == user;
    setState(() {
      _busy = false;
      _result = same ? result : null;
      _resultOwner = same ? user : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(practiceAiCatalogProvider).asData?.value;
    final guest = ref.watch(guestModeProvider);
    final user = ref.watch(authSessionControllerProvider).session.userId;
    if (guest ||
        user == null ||
        !ref.watch(practiceAiPilotUsersProvider).contains(user) ||
        catalog == null ||
        !catalog.supports(widget.question, widget.selectedAnswer)) {
      return const SizedBox.shrink();
    }
    final result = !guest && user == _resultOwner ? _result : null;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Bantuan AI · Percubaan',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...[
            if (result?.code == 'selected') ...[
              const Text(
                'Petunjuk yang dipilih AI — baca bersama soalan penuh:',
              ),
              for (final quote in result!.quotes)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text('“$quote”'),
                ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'AI boleh tersilap. Semak semula dengan penerangan di atas.',
                style: TextStyle(color: AppColors.secondaryText),
              ),
            ] else if (result != null)
              Text(
                result.code == 'daily_limit'
                    ? 'Had bantuan AI hari ini telah dicapai. Teruskan menggunakan penerangan di atas.'
                    : 'Bantuan AI belum tersedia untuk soalan ini sekarang. Penerangan di atas kekal tersedia.',
              ),
            if (result == null)
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _ask(catalog.version, user),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_outlined),
                label: Text(
                  _busy
                      ? 'Sedang mencari petunjuk…'
                      : 'Bantu kenal pasti petunjuk',
                ),
              ),
          ],
        ],
      ),
    );
  }
}
