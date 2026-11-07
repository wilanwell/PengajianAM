import 'package:shared_preferences/shared_preferences.dart';

String essayStorageKey(String owner, String essayId) => owner == 'preview'
    ? 'essay_preview_v1_$essayId'
    : 'essay_practice_v1/$owner/$essayId';

Future<void> clearEssayProgress(String owner) async {
  final prefs = await SharedPreferences.getInstance();
  final prefix = essayStorageKey(owner, '');
  for (final key in prefs.getKeys().where((key) => key.startsWith(prefix))) {
    await prefs.remove(key);
  }
}
