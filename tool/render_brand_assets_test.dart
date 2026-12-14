// Renders the pals picture into the PNG files that the icon and splash
// tools need. Run it again whenever the picture changes (after
// tool/import_pals_picture.py):
//
//   flutter test tool/render_brand_assets_test.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
//
// It lives in tool/, so normal `flutter test` runs never execute it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'icon_background.dart';

const _pals = 'assets/branding/pals.png';
const _out = 'assets/branding';

/// Draws the pals centred, fitted inside a square [artSize] wide.
Future<void> _render({
  required String file,
  required int size,
  double artSize = 0,
  bool background = false,
}) async {
  final codec = await ui.instantiateImageCodec(File(_pals).readAsBytesSync());
  final pals = (await codec.getNextFrame()).image;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (background) {
    paintIconBackground(canvas, size.toDouble());
  }

  // An art size of 0 draws the background alone.
  if (artSize > 0) {
    final scale =
        artSize / [pals.width, pals.height].reduce((a, b) => a > b ? a : b);
    final width = pals.width * scale;
    final height = pals.height * scale;
    canvas.drawImageRect(
      pals,
      Rect.fromLTWH(0, 0, pals.width.toDouble(), pals.height.toDouble()),
      Rect.fromLTWH((size - width) / 2, (size - height) / 2, width, height),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$_out/$file')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('render brand PNGs', () async {
    // Older launchers: the whole square is shown, on the sunburst.
    await _render(file: 'icon.png', size: 1024, artSize: 760, background: true);
    // Adaptive icons' background layer: the sunburst alone.
    await _render(file: 'icon_background.png', size: 1024, background: true);
    // Adaptive icons: the launcher crops to a shape and may show only the
    // central 66 of 108 units. flutter_launcher_icons then adds a 16% inset,
    // so 700 becomes about 476, whose corners stay inside that safe circle.
    await _render(file: 'icon_foreground.png', size: 1024, artSize: 700);
    // Splash before Android 12: drawn at a quarter size, so 180dp wide.
    await _render(file: 'splash.png', size: 768, artSize: 720);
    // Android 12+ splash: shown inside a circle two-thirds of the image.
    await _render(file: 'splash_android12.png', size: 1152, artSize: 560);
  });
}
