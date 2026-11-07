import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/config/supabase_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ordinary launch loads the real bundled asset without dart defines',
    () async {
      final config = await SupabaseConfig.load();
      expect(config.url, 'https://lsgthdkglziuzitkmcyn.supabase.co');
      expect(config.validate, returnsNormally);
    },
  );

  test(
    'existing URL-only launch uses the matching bundled public key',
    () async {
      final config = await SupabaseConfig.load(
        environment: const SupabaseConfig(
          url: 'https://lsgthdkglziuzitkmcyn.supabase.co',
          publishableKey: '',
        ),
      );
      expect(config.publishableKey, startsWith('sb_publishable_'));
    },
  );

  test('complete overrides select another project', () async {
    final config = await SupabaseConfig.load(
      environment: const SupabaseConfig(
        url: 'https://another.supabase.co',
        publishableKey: 'sb_publishable_another',
      ),
    );
    expect(config.url, 'https://another.supabase.co');
    expect(config.publishableKey, 'sb_publishable_another');
  });

  test('partial override cannot mix projects', () async {
    await expectLater(
      SupabaseConfig.load(
        environment: const SupabaseConfig(
          url: 'https://another.supabase.co',
          publishableKey: '',
        ),
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      SupabaseConfig.load(
        environment: const SupabaseConfig(
          url: '',
          publishableKey: 'sb_publishable_another',
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('bundled client build configuration supplies a valid public key', () {
    final values =
        jsonDecode(File('config/supabase.json').readAsStringSync())
            as Map<String, dynamic>;
    final config = SupabaseConfig(
      url: values['SUPABASE_URL'] as String,
      publishableKey: values['SUPABASE_PUBLISHABLE_KEY'] as String,
    );
    expect(config.url, 'https://lsgthdkglziuzitkmcyn.supabase.co');
    expect(config.validate, returnsNormally);
    expect(
      values.keys,
      unorderedEquals(['SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY']),
    );
  });

  test('menerima konfigurasi Supabase yang sah', () {
    const config = SupabaseConfig(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_example_key',
    );

    expect(config.validate, returnsNormally);
  });

  test('menolak Supabase URL kosong', () {
    const config = SupabaseConfig(
      url: '',
      publishableKey: 'sb_publishable_example_key',
    );

    expect(config.validate, throwsA(isA<StateError>()));
  });

  test('menolak URL yang bukan HTTPS', () {
    const config = SupabaseConfig(
      url: 'http://example.supabase.co',
      publishableKey: 'sb_publishable_example_key',
    );

    expect(config.validate, throwsA(isA<StateError>()));
  });

  test('menolak key yang bukan publishable key', () {
    const config = SupabaseConfig(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_secret_example_key',
    );

    expect(config.validate, throwsA(isA<StateError>()));
  });
}
