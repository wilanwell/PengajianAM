import 'package:flutter/material.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_preview_page.dart';

void main() => runApp(
  MaterialApp(
    title: 'Pratonton Bahagian C',
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    home: EssayPracticePage(
      owner: 'preview',
      semester: switch (Uri.base.queryParameters['semester']) {
        '1' => 1,
        '3' => 3,
        _ => 2,
      },
    ),
  ),
);
