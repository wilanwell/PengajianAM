// Technical export for the existing Play developer brand assets.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:image/image.dart' as raster;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('export developer icon and header to Play Console specifications', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final output = Directory('release/google-play/developer-profile')
        ..createSync(recursive: true);
      final fontRoot =
          Platform.environment['PLAY_FONT_DIR'] ??
          'C:/flutter/bin/cache/artifacts/material_fonts';
      final fonts = FontLoader('Roboto');
      for (final font in [
        'roboto-regular.ttf',
        'roboto-medium.ttf',
        'roboto-bold.ttf',
      ]) {
        fonts.addFont(
          Future.value(
            ByteData.sublistView(File('$fontRoot/$font').readAsBytesSync()),
          ),
        );
      }
      await fonts.load();
      final icon = raster.decodePng(
        File('release/google-play/graphics/app-icon-512.png').readAsBytesSync(),
      )!;
      await File(
        '${output.path}/developer-icon-512.png',
      ).writeAsBytes(raster.encodePng(icon.convert(numChannels: 3), level: 9));
      final codec = await ui.instantiateImageCodec(
        File(
          'release/google-play/source/feature-artwork.png',
        ).readAsBytesSync(),
      );
      final art = (await codec.getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const bounds = Rect.fromLTWH(0, 0, 4096, 2304);
      canvas.drawColor(const Color(0xFF0B2550), BlendMode.src);
      final sourceWidth = art.height * 16 / 9;
      canvas.drawImageRect(
        art,
        Rect.fromLTWH(
          art.width - sourceWidth,
          0,
          sourceWidth,
          art.height.toDouble(),
        ),
        bounds,
        Paint()..filterQuality = FilterQuality.high,
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xFF0B2550),
              Color(0xFA0B2550),
              Color(0xC00B2550),
              Color(0x000B2550),
            ],
            stops: [0, .28, .45, .72],
          ).createShader(bounds),
      );
      void label(
        String value,
        Offset offset,
        double size,
        Color color,
        FontWeight weight,
        double width,
      ) {
        final text = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: value,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: size,
              color: color,
              fontWeight: weight,
              height: 1.12,
            ),
          ),
        )..layout(maxWidth: width);
        text.paint(canvas, offset);
      }

      label(
        'Welljoel Ali @ Walter',
        const Offset(440, 610),
        84,
        const Color(0xFFE5BE60),
        FontWeight.w500,
        1900,
      );
      label(
        'Belajar dengan\nlebih teratur.',
        const Offset(432, 790),
        172,
        Colors.white,
        FontWeight.w700,
        1860,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(440, 1238, 190, 12),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0xFFD6A323),
      );
      label(
        'Latihan objektif. Kemajuan yang jelas.',
        const Offset(440, 1330),
        64,
        const Color(0xFFD6E3F8),
        FontWeight.w400,
        1850,
      );
      final picture = recorder.endRecording();
      final rendered = await picture.toImage(4096, 2304);
      final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
      final decoded = raster
          .decodePng(bytes!.buffer.asUint8List())!
          .convert(numChannels: 3);
      var quality = 90;
      var jpeg = raster.encodeJpg(decoded, quality: quality);
      while (jpeg.length > 1000000 && quality > 50) {
        quality -= 5;
        jpeg = raster.encodeJpg(decoded, quality: quality);
      }
      expect(jpeg.length, lessThanOrEqualTo(1000000));
      await File(
        '${output.path}/developer-header-4096x2304.jpg',
      ).writeAsBytes(jpeg);
      rendered.dispose();
      picture.dispose();
      art.dispose();
      codec.dispose();
      // ignore: avoid_print
      print(
        'Developer header: 4096x2304, ${jpeg.length} bytes, JPEG quality $quality',
      );
    });
  });
}
