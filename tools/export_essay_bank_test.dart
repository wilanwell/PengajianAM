// Exports the bundled Section C essays as the server seed.
//
// Run: flutter test tools/export_essay_bank_test.dart
// Writes content/essays/essay-bank.json. The migration that seeds
// public.essays embeds the same payload; test/features/essay_preview/
// essay_bank_sync_test.dart fails when the two drift apart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_pilots.dart';

Map<String, Object?> essayBankSeed() => {
  'schemaVersion': 1,
  'essays': [
    for (final semester in [1, 2, 3])
      for (final (index, essay) in essaysForSemester(semester).indexed)
        {
          'id': essay.id,
          'semester': semester,
          'sortOrder': index + 1,
          'content': essay.toJson(),
        },
  ],
};

void main() {
  test('export bundled essays', () {
    final file = File('content/essays/essay-bank.json')
      ..parent.createSync(recursive: true);
    file.writeAsStringSync(
      '${const JsonEncoder.withIndent(' ').convert(essayBankSeed())}\n',
    );
  });
}
