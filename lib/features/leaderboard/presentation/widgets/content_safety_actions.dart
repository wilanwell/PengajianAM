import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/support_information.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../home/presentation/controllers/home_controller.dart';
import '../../../profile/presentation/providers/profile_photo_providers.dart';
import '../../data/repositories/content_safety_repository.dart';
import '../../domain/entities/leaderboard_entry.dart';
import '../controllers/leaderboard_controller.dart';

class ContentSafetyActions extends ConsumerStatefulWidget {
  const ContentSafetyActions({required this.entry, super.key});
  final LeaderboardEntry entry;
  @override
  ConsumerState<ContentSafetyActions> createState() =>
      _ContentSafetyActionsState();
}

class _ContentSafetyActionsState extends ConsumerState<ContentSafetyActions> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => widget.entry.isCurrentUser
      ? const SizedBox.shrink()
      : PopupMenuButton<String>(
          tooltip: 'Lapor atau sekat ${widget.entry.nickname}',
          enabled: !_busy,
          icon: const Icon(Icons.more_horiz_rounded),
          onSelected: _act,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'report',
              child: Text('Lapor pengguna / foto'),
            ),
            PopupMenuItem(value: 'block', child: Text('Sekat pengguna')),
          ],
        );

  Future<void> _act(String action) async {
    final snapshot = ref.read(leaderboardControllerProvider);
    final repository = ref.read(contentSafetyRepositoryProvider);
    if (action == 'report') {
      final report = await showDialog<({String reason, String details})>(
        context: context,
        builder: (_) => const ContentReportDialog(),
      );
      if (report == null || !mounted) return;
      await _run(
        () => repository.report(
          widget.entry,
          snapshot,
          report.reason,
          report.details,
        ),
        'Laporan dihantar untuk semakan moderator.',
      );
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sekat pengguna ini?'),
          content: const Text(
            'Anda dan pengguna ini tidak akan melihat satu sama lain dalam ranking. Anda boleh membuka sekatan melalui Keselamatan komuniti. Kedudukan ranking asal dikekalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sekat'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await _run(() async {
        await repository.block(widget.entry, snapshot);
        ref.invalidate(profilePhotoUrlProvider);
        // Clear caches immediately, including data held by the Home tab.
        final controller = ref.read(leaderboardControllerProvider.notifier);
        controller.reset();
        ref.read(homeControllerProvider.notifier).reset();
        await controller.loadLeaderboard(
          period: snapshot.period,
          forceRefresh: true,
        );
      }, 'Pengguna telah disekat.');
    }
  }

  Future<void> _run(Future<void> Function() action, String message) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _message(message);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        _message(
          'Tindakan tidak dapat disahkan. Muat semula ranking dan cuba lagi. Untuk laporan segera, hubungi ${SupportInformation.supportEmail}.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class ContentReportDialog extends StatefulWidget {
  const ContentReportDialog({super.key});
  @override
  State<ContentReportDialog> createState() => _ContentReportDialogState();
}

class _ContentReportDialogState extends State<ContentReportDialog> {
  String _reason = 'other';
  final _details = TextEditingController();
  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Lapor pengguna / foto'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Pilih sebab laporan. Identiti pelapor tidak dikongsi dengan pengguna yang dilaporkan. Moderator akan menyemak dan mengambil tindakan yang sesuai.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Sebab laporan'),
            items: contentReportReasons.entries
                .map(
                  (e) => DropdownMenuItem(
                    value: e.key,
                    child: Text(e.value, maxLines: 2),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _reason = value!),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _details,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Maklumat tambahan (pilihan)',
              helperText: 'Elakkan maklumat peribadi yang tidak diperlukan.',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () =>
            Navigator.pop(context, (reason: _reason, details: _details.text)),
        child: const Text('Hantar Laporan'),
      ),
    ],
  );
}
