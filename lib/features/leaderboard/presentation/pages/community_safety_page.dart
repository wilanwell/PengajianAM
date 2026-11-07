import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/constants/support_information.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../home/presentation/controllers/home_controller.dart';
import '../../../profile/presentation/providers/profile_photo_providers.dart';
import '../../data/repositories/content_safety_repository.dart';
import '../controllers/leaderboard_controller.dart';

class CommunitySafetyPage extends ConsumerStatefulWidget {
  const CommunitySafetyPage({super.key});
  @override
  ConsumerState<CommunitySafetyPage> createState() =>
      _CommunitySafetyPageState();
}

class _CommunitySafetyPageState extends ConsumerState<CommunitySafetyPage> {
  bool _loading = true,
      _moderator = false,
      _includeReviewed = false,
      _busy = false;
  String? _error;
  List<Map<String, dynamic>> _blocks = [], _reports = [];
  int _reportPage = 0;
  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(contentSafetyRepositoryProvider);
      final blocks = await repo.blockedUsers();
      final moderator = await repo.isModerator();
      final reports = moderator
          ? await repo.reports(
              includeReviewed: _includeReviewed,
              offset: _reportPage * 100,
            )
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _blocks = blocks;
        _moderator = moderator;
        _reports = reports;
      });
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        setState(
          () => _error =
              'Maklumat keselamatan tidak dapat dimuatkan. Sila cuba semula.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ref.invalidate(profilePhotoUrlProvider);
      ref.read(leaderboardControllerProvider.notifier).reset();
      ref.read(homeControllerProvider.notifier).reset();
      _reportPage = 0;
      await _load();
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tindakan tidak dapat disahkan. Muat semula dan cuba lagi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unblock(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Buka sekatan ${row['label']}?'),
        content: const Text(
          'Anda dan pengguna ini boleh melihat satu sama lain dalam ranking semula.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buka Sekatan'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(
        () => ref
            .read(contentSafetyRepositoryProvider)
            .unblock(row['id'] as String),
      );
    }
  }

  Future<void> _review(Map<String, dynamic> report, String action) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _ReviewNoteDialog(action: action),
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref
          .read(contentSafetyRepositoryProvider)
          .review(report['id'] as String, action, note),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Keselamatan komuniti')),
    body: SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: AppSpacing.screenPadding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Cuba Semula'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: AppSpacing.screenPadding,
                children: [
                  Text(
                    'Pengguna disekat',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Sekatan disimpan pada akaun anda dan kekal apabila tempoh ranking berubah. Nombor ranking asal dikekalkan. Nama samaran di bawah ialah nama ketika sekatan dibuat.',
                  ),
                  if (_blocks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('Tiada pengguna disekat.'),
                    ),
                  for (final row in _blocks)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.person_off_outlined),
                        title: Text(row['label'] as String),
                        subtitle: Text(_date(row['createdAt'])),
                        trailing: TextButton(
                          onPressed: _busy ? null : () => _unblock(row),
                          child: const Text('Buka Sekatan'),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    'Untuk melaporkan pengguna atau foto, tekan menu ••• pada peserta ranking. Laporan dihantar kepada moderator. Untuk bantuan atau rayuan, hubungi:',
                  ),
                  const SelectableText(SupportInformation.supportEmail),
                  if (_moderator) ...[
                    const Divider(height: 40),
                    Text(
                      'Semakan moderator',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text(
                      'Semak foto dan sebab laporan sebelum bertindak. Penghapusan foto menggantikannya dengan avatar. Sekatan foto menghalang muat naik baharu sehingga dipulihkan. Setiap keputusan direkodkan.',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Sertakan laporan disemak'),
                      value: _includeReviewed,
                      onChanged: _busy
                          ? null
                          : (value) {
                              setState(() {
                                _includeReviewed = value;
                                _reportPage = 0;
                              });
                              _load();
                            },
                    ),
                    const Text(
                      '100 laporan setiap halaman, paling lama dahulu. Tarik untuk muat semula.',
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton(
                          onPressed: _busy || _reportPage == 0
                              ? null
                              : () {
                                  _reportPage--;
                                  _load();
                                },
                          child: const Text('Sebelumnya'),
                        ),
                        Text('Halaman ${_reportPage + 1}'),
                        TextButton(
                          onPressed: _busy || _reports.length < 100
                              ? null
                              : () {
                                  _reportPage++;
                                  _load();
                                },
                          child: const Text('Seterusnya'),
                        ),
                      ],
                    ),
                    if (_reports.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('Tiada laporan untuk disemak.'),
                      ),
                    for (final report in _reports)
                      Card(
                        child: Padding(
                          padding: AppSpacing.cardPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (report['photo_path'] case final String path)
                                _ReportedPhoto(path: path),
                              Text(
                                contentReportReasons[report['reason']] ??
                                    'Laporan pengguna',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                'Status: ${report['status']} · ${_date(report['created_at'])}',
                              ),
                              if ((report['details'] as String).isNotEmpty)
                                Text(report['details'] as String),
                              const SizedBox(height: AppSpacing.sm),
                              const Text(
                                'Jika foto tiada, fail mungkin sudah dibuang oleh pemilik atau dibersihkan. Jangan andaikan pelanggaran tanpa bukti.',
                              ),
                              for (final log
                                  in (report['actions'] as List? ?? []))
                                Text('${log['action']}: ${log['note']}'),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (report['status'] == 'pending') ...[
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _review(report, 'dismiss'),
                                      child: const Text('Tiada Pelanggaran'),
                                    ),
                                    if (report['photo_path'] != null)
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _review(
                                                report,
                                                'remove_photo',
                                              ),
                                        child: const Text('Buang Foto'),
                                      ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _review(
                                              report,
                                              'restrict_photos',
                                            ),
                                      child: const Text('Sekat Muat Naik Foto'),
                                    ),
                                  ],
                                  if (report['restricted'] == true)
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _review(
                                              report,
                                              'restore_photos',
                                            ),
                                      child: const Text('Pulihkan Muat Naik'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
    ),
  );

  String _date(dynamic value) {
    final date = DateTime.tryParse(value.toString())?.toLocal();
    return date == null ? '' : '${date.day}/${date.month}/${date.year}';
  }
}

class _ReviewNoteDialog extends StatefulWidget {
  const _ReviewNoteDialog({required this.action});
  final String action;
  @override
  State<_ReviewNoteDialog> createState() => _ReviewNoteDialogState();
}

class _ReportedPhoto extends ConsumerWidget {
  const _ReportedPhoto({required this.path});
  final String path;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(profilePhotoUrlProvider(path))
      .when(
        data: (url) => Image.network(
          url,
          height: 240,
          width: double.infinity,
          fit: BoxFit.contain,
          errorBuilder: (_, error, stack) => const Text('Foto tidak tersedia.'),
        ),
        loading: () => const SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, stack) =>
            const Text('Foto tidak tersedia. Muat semula atau cuba kemudian.'),
      );
}

class _ReviewNoteDialogState extends State<_ReviewNoteDialog> {
  final _note = TextEditingController();
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sahkan keputusan moderator'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Tindakan: ${widget.action}. Keputusan dan sebab akan direkodkan dalam log moderasi.',
          ),
          TextField(
            controller: _note,
            maxLength: 1000,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Sebab keputusan (wajib)',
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
        onPressed: _note.text.trim().length < 3
            ? null
            : () => Navigator.pop(context, _note.text.trim()),
        child: const Text('Sahkan'),
      ),
    ],
  );
}
