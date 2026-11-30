import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/pages/leaderboard_page.dart';

void main() {
  test('shows the local clock for a UTC server time', () {
    // As parsed from the server, e.g. "2026-11-10T03:15:00+00:00".
    final serverTime = DateTime.parse('2026-11-10T03:15:00+00:00');
    expect(serverTime.isUtc, isTrue);

    final local = serverTime.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    expect(
      leaderboardLastUpdatedLabel(serverTime),
      'Dikemas kini pada ${two(local.hour)}:${two(local.minute)}',
    );
  });

  test('a UTC time and the same instant in +08:00 give the same label', () {
    final utc = DateTime.parse('2026-11-10T03:15:00Z');
    final kl = DateTime.parse('2026-11-10T11:15:00+08:00');
    expect(leaderboardLastUpdatedLabel(utc), leaderboardLastUpdatedLabel(kl));
  });

  test('missing time says it has not been updated', () {
    expect(leaderboardLastUpdatedLabel(null), 'Belum dikemas kini');
  });
}
