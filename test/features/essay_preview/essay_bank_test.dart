import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_bank_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_pilots.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Map<String, dynamic>> rowsFor(int semester) => [
  for (final (index, essay) in essaysForSemester(semester).indexed)
    {
      'id': essay.id,
      'sort_order': index + 1,
      'content': jsonDecode(jsonEncode(essay.toJson())),
    },
];

void main() {
  final seed = {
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

  test('every bundled essay survives the server format unchanged', () {
    for (final semester in [1, 2, 3]) {
      for (final essay in essaysForSemester(semester)) {
        final json = jsonDecode(jsonEncode(essay.toJson()));
        final copy = EssayPilot.fromJson(essay.id, json);
        expect(jsonEncode(copy.toJson()), jsonEncode(essay.toJson()));
        expect(copy.exampleOutline(), essay.exampleOutline());
      }
    }
  });

  test('seed file and migration carry exactly the bundled essays', () {
    final expected = jsonDecode(jsonEncode(seed));
    final file = jsonDecode(
      File('content/essays/essay-bank.json').readAsStringSync(),
    );
    expect(file, expected, reason: 'Run tools/export_essay_bank_test.dart');
    final sql = File(
      'supabase/migrations/20261111150000_add_essay_bank.sql',
    ).readAsStringSync();
    final payload = RegExp(
      r'\$essays\$(.*?)\$essays\$',
      dotAll: true,
    ).firstMatch(sql)!.group(1)!;
    expect(jsonDecode(payload), expected);
  });

  test('broken server content is refused', () {
    final good = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(essayPilots[1].toJson())),
    );
    Map<String, dynamic> broken(void Function(Map<String, dynamic>) change) {
      final copy = Map<String, dynamic>.from(jsonDecode(jsonEncode(good)));
      change(copy);
      return copy;
    }

    for (final content in [
      broken((j) => j['schemaVersion'] = 2),
      broken((j) => j['pattern'] = 'triple'),
      broken((j) => j.remove('requiredConcept')),
      broken((j) => (j['cards'] as List)[0]['group'] = 5),
      broken((j) => j['correctFocus'] = [9]),
      broken((j) => (j['focusChoices'] as List).removeLast()),
      broken((j) => j['cards'] = (j['cards'] as List).take(3).toList()),
    ]) {
      expect(() => EssayPilot.fromJson('x', content), throwsFormatException);
    }
    expect(
      () => EssayBankRepository.parseRows(3, rowsFor(1)),
      throwsFormatException,
      reason: 'Semester 3 essays have four ideas',
    );
    expect(
      () => EssayBankRepository.parseRows(1, [...rowsFor(1), rowsFor(1)[0]]),
      throwsFormatException,
    );
  });

  group('EssayBankRepository', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('uses and saves the server bank in sort order', () async {
      // Rows may arrive in any order; the bank shows them by sort_order.
      final server = rowsFor(2).reversed.toList();
      final repo = EssayBankRepository(fetchRows: (_) async => server);
      final essays = await repo.load(2);
      expect(essays.map((e) => e.id), essaysForSemester(2).map((e) => e.id));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(EssayBankRepository.cacheKey(2)), isNotNull);
    });

    test('falls back to bundled essays without a network or a copy', () async {
      final repo = EssayBankRepository(
        fetchRows: (_) async => throw const SocketException('offline'),
      );
      expect(
        (await repo.load(1)).map((e) => e.id),
        essaysForSemester(1).map((e) => e.id),
      );
    });

    test('opens the saved copy at once and refreshes it', () async {
      final saved = rowsFor(3).take(2).toList();
      SharedPreferences.setMockInitialValues({
        EssayBankRepository.cacheKey(3): jsonEncode(saved),
      });
      final server = rowsFor(3);
      var calls = 0;
      final repo = EssayBankRepository(
        fetchRows: (_) async {
          calls++;
          return server;
        },
      );
      expect((await repo.load(3)).length, 2);
      await pumpEventQueue();
      expect(calls, 1);
      expect((await repo.load(3)).length, server.length);
    });

    test('never saves or shows an invalid server reply', () async {
      final server = rowsFor(1)..[0] = {'id': 'bad', 'content': {}};
      final repo = EssayBankRepository(fetchRows: (_) async => server);
      expect(
        (await repo.load(1)).map((e) => e.id),
        essaysForSemester(1).map((e) => e.id),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(EssayBankRepository.cacheKey(1)), isNull);
    });
  });
}
