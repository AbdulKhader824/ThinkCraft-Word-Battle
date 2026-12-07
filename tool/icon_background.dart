import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The app icon's background: a warm yellow sunburst, so the logo's navy
/// outlines stand out. Used by the brand renderer and the store icon.
void paintIconBackground(Canvas canvas, double size) {
  final rect = Rect.fromLTWH(0, 0, size, size);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFFF3A8), Color(0xFFFFC233)],
        radius: 0.75,
      ).createShader(rect),
  );
  final center = Offset(size / 2, size / 2);
  final rays = Paint()..color = const Color(0x33FFFFFF);
  const count = 16;
  for (var i = 0; i < count; i++) {
    final start = i * 2 * math.pi / count;
    final end = start + math.pi / count;
    canvas.drawPath(
      Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + size * math.cos(start),
          center.dy + size * math.sin(start),
        )
        ..lineTo(
          center.dx + size * math.cos(end),
          center.dy + size * math.sin(end),
        )
        ..close(),
      rays,
    );
  }
}
