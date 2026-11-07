import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'personal_practice_store.dart';

final personalPracticeStoreProvider = Provider(
  (ref) => PersonalPracticeStore(),
);
