import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A river crossing and the stepped skyline of Ho Chi Minh City.
class Skyline extends CustomPainter {
  const Skyline({this.phase = 0});
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 160, size.height / 152);
    const blue = AppTheme.brand;
    const ink = AppTheme.navy;
    const haze = Color(0xff95bcff);
    const light = Color(0xff6698ff);
    final paint = Paint();
    void block(double x, double y, double w, double h, Color color) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    void line(double x, double y, double x2, double y2, Color c,
            [double weight = 1.3]) =>
        canvas.drawLine(
            Offset(x, y),
            Offset(x2, y2),
            paint
              ..color = c
              ..strokeWidth = weight
              ..strokeCap = StrokeCap.round);
    canvas.drawCircle(
        Offset(88, 69 - phase * 9), 46, paint..color = AppTheme.sun);
    for (final x in [28.0, 52.0, 132.0]) {
      final y = x == 52 ? 27.0 : 48.0;
      line(x + 5 * phase, y, x + 5 + 5 * phase, y + 2.5, ink);
      line(x + 5 + 5 * phase, y + 2.5, x + 10 + 5 * phase, y - 1, ink);
    }
    for (final (x, y, w) in [
      (12, 103, 22),
      (28, 92, 22),
      (46, 73, 16),
      (60, 83, 28),
      (114, 62, 22),
      (133, 81, 32)
    ]) {
      block(
          x.toDouble(), y.toDouble(), w.toDouble(), (126 - y).toDouble(), haze);
    }
    block(75, 66, 36, 60, blue);
    block(82, 46, 22, 80, blue);
    block(90, 33, 9, 93, blue);
    block(93, 13, 2, 26, blue);
    block(97, 33, 2, 93, ink);
    block(101, 46, 4, 80, ink);
    block(107, 66, 5, 60, ink);
    for (var i = 0; i < 3; i++) {
      block(77 + i * 7, 69 - i * 16, 2, 50 + i * 16, light);
    }
    block(125, 88, 22, 37, blue);
    block(143, 72, 17, 53, ink);
    for (var y = 79.0; y < 117; y += 6) {
      block(148, y, 10, 2, light);
    }
    block(55, 96, 19, 30, ink);
    block(111, 103, 21, 25, ink);
    block(22, 119, 138, 10, ink);
    for (var i = 0; i < 5; i++) {
      line(42, 66 + i * 6, 84 - i * 8, 116, Colors.white, 1.6);
      line(42, 66 + i * 6, 2 + i * 8, 116, Colors.white, 1.6);
    }
    canvas.drawPath(
        Path()
          ..moveTo(37, 122)
          ..lineTo(41, 60)
          ..lineTo(44, 60)
          ..lineTo(48, 122)
          ..close(),
        paint..color = blue);
    line(0, 117, 160, 117, blue, 4);
    line(0, 120, 160, 120, Colors.white, 1.4);
    canvas.drawPath(
        Path()
          ..moveTo(0, 152)
          ..quadraticBezierTo(50, 121, 160, 126)
          ..lineTo(160, 152)
          ..close(),
        paint..color = light);
    line(64 + 8 * phase, 136, 105 + 8 * phase, 136, Colors.white, 2);
    line(89 - 6 * phase, 141, 114 - 6 * phase, 141, Colors.white);
    line(127, 132, 155, 132, haze, 2);
    line(30, 147, 61, 147, haze, 2);
  }

  @override
  bool shouldRepaint(Skyline oldDelegate) => oldDelegate.phase != phase;
}
