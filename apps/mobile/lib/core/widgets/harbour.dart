import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// The tower shows the local start time. Only the hands, birds and boat move.
class Harbour extends StatelessWidget {
  const Harbour({super.key, this.time, this.cover = false, this.voyage});

  final DateTime? time;
  final bool cover;
  final double? voyage;

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final still = Motion.reduced(context);

    Widget scene(double progress) => CustomPaint(
      painter: _HarbourPainter(
        night: night,
        cover: cover,
        time: time,
        progress: progress,
        voyage: voyage,
      ),
      size: Size.infinite,
    );

    return ClipRect(
      child: RepaintBoundary(
        child: still
            ? scene(1)
            : const SizedBox.expand().animate().custom(
                duration: const Duration(milliseconds: 1200),
                curve: Curves.easeOutCubic,
                builder: (_, progress, _) => scene(progress),
              ),
      ),
    );
  }
}

class _HarbourPainter extends CustomPainter {
  const _HarbourPainter({
    required this.night,
    required this.cover,
    required this.time,
    required this.progress,
    required this.voyage,
  });

  final bool night, cover;
  final DateTime? time;
  final double progress;
  final double? voyage;

  static const _ink = Color(0xff202056);
  static const _tile = Color(0xffda5d60);
  static const _lit = Color(0xffffd896);
  static const _pearl = Color(0xfffff0c9);

  Paint _fill(Color color) => Paint()..color = color;

  void _box(Canvas c, Color color, double x, double y, double w, double h) {
    c.drawRect(Rect.fromLTWH(x, y, w, h), _fill(color));
  }

  void _shape(Canvas c, Color color, List<double> points) {
    c.drawPath(
      Path()..addPolygon([
        for (var i = 0; i < points.length; i += 2)
          Offset(points[i], points[i + 1]),
      ], true),
      _fill(color),
    );
  }

  void _line(Canvas c, Color color, Offset a, Offset b, double width) {
    c.drawLine(
      a,
      b,
      _fill(color)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Draw in poster coordinates. Anchor the coastline to the lower right
    // so a large type setting can add sky without stretching the clock.
    final scale = cover
        ? math.min(size.width / 265, size.height / 220)
        : math.min(size.width / 370, size.height / 194);
    final dx = size.width - (cover ? 394 : 380) * scale;
    final dy = size.height - (cover ? 205 : 190) * scale;

    canvas.translate(dx, dy);
    canvas.scale(scale);

    final bounds = Rect.fromLTWH(
      -dx / scale,
      -dy / scale,
      size.width / scale,
      size.height / scale,
    );
    _sky(canvas, bounds);
    _coast(canvas, bounds);

    if (voyage == null) {
      _village(canvas);
    } else {
      _boat(canvas, 245 + 85 * voyage! - 14 * (1 - progress), 164, 2.2);
    }

    if (!cover) {
      final shade = night ? const Color(0xff252558) : const Color(0xff3b399f);
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            colors: [
              shade,
              shade.withValues(alpha: .93),
              shade.withValues(alpha: 0),
            ],
            stops: const [.32, .43, .74],
          ).createShader(bounds),
      );
    }
  }

  void _sky(Canvas c, Rect bounds) {
    final glow = Offset(voyage == null ? 273 : 307, 89 + 10 * (1 - progress));
    final sky = night
        ? const [Color(0xff181b4a), Color(0xff434599), Color(0xffa282c6)]
        : const [Color(0xff5751c9), Color(0xffad96f0), Color(0xffffb393)];

    c.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
          stops: const [0, .6, 1],
        ).createShader(Rect.fromLTRB(0, bounds.top, 380, 140)),
    );

    final light = night ? const Color(0xffb7cfff) : const Color(0xffffcd96);
    c.drawCircle(
      glow,
      120,
      Paint()
        ..shader = RadialGradient(
          colors: [
            light,
            light.withValues(alpha: .43),
            light.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: glow, radius: 120)),
    );

    final random = math.Random(9);
    for (var i = 0; i < (night ? 80 : 22); i++) {
      final point = Offset(
        bounds.left + random.nextDouble() * bounds.width,
        bounds.top + random.nextDouble() * (100 - bounds.top),
      );
      c.drawCircle(point, random.nextDouble() * .84, _fill(Colors.white70));
    }

    c.drawCircle(
      glow,
      night ? 22 : 31,
      _fill(night ? const Color(0xfff0f4ff) : _pearl),
    );

    for (final (x, y, w) in [
      (200.0, 69.0, 44.0),
      (239.0, 103.0, 66.0),
      (366.0, 60.0, 32.0),
      (373.0, 65.0, 17.0),
      (167.0, 86.0, 36.0),
    ]) {
      _shape(c, Colors.white.withValues(alpha: night ? .14 : .48), [
        x - w,
        y,
        x - w * .42,
        y - 2,
        x - w * .24,
        y - 1,
        x,
        y - 4,
        x + w * .33,
        y - 1,
        x + w,
        y,
      ]);
    }

    for (final (x, y, r) in [
      (251.0, 38.0, 1.0),
      (235.0, 46.0, .62),
      (269.0, 52.0, .74),
    ]) {
      c.save();
      c.translate(x - (1 - progress) * 25 * r, y + (1 - progress) * 9);
      c.scale(r);
      final flap = math.sin(progress * math.pi * 4) * 2;

      c.drawPath(
        Path()
          ..moveTo(-7, -3 + flap)
          ..quadraticBezierTo(-3, -3, 0, 0)
          ..quadraticBezierTo(2, -4, 7, -5 + flap)
          ..quadraticBezierTo(3, -2, 0, 2)
          ..close(),
        _fill(night ? Colors.white70 : _ink),
      );
      c.restore();
    }
  }

  void _coast(Canvas c, Rect bounds) {
    _shape(c, const Color(0xff8d78bb), [
      -400,
      129,
      80,
      125,
      161,
      77,
      214,
      118,
      231,
      110,
      261,
      129,
      318,
      99,
      341,
      110,
      408,
      65,
      408,
      157,
      -400,
      157,
    ]);
    _shape(c, const Color(0xff605caa), [
      -400,
      150,
      90,
      151,
      170,
      98,
      202,
      118,
      223,
      123,
      250,
      141,
      281,
      131,
      309,
      118,
      320,
      120,
      404,
      92,
      404,
      157,
    ]);

    final water = Rect.fromLTRB(bounds.left, 141, bounds.right, bounds.bottom);
    c.drawRect(
      water,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            night ? const Color(0xff6e75bd) : const Color(0xffb591d9),
            const Color(0xff454595),
          ],
        ).createShader(water),
    );

    final random = math.Random(12);
    for (var i = 0; i < 65; i++) {
      final x = 140 + random.nextDouble() * 240;
      final y = 142 + random.nextDouble() * 52;
      final reflected = (x - 270).abs() < 20;

      _box(
        c,
        reflected ? _lit : Colors.white30,
        x,
        y,
        2 + random.nextDouble() * 12,
        .85,
      );
    }

    if (voyage == null) _boat(c, 237 + progress * 9, 158, .66);
  }

  void _boat(Canvas c, double x, double y, double scale) {
    c.save();
    c.translate(x, y);
    c.scale(scale);

    _shape(c, _ink, [-12, 0, 12, -1, 7, 3, -8, 3]);
    _shape(c, _pearl, [-1, -26, -1, -2, -11, -2]);
    _shape(c, _lit, [1, -19, 10, -3, 1, -2]);
    _box(c, Colors.white54, -12, 5, 18, .7);
    c.restore();
  }

  void _village(Canvas c) {
    const hill = Color(0xff363273);
    _shape(c, hill, [
      224,
      177,
      268,
      159,
      287,
      131,
      304,
      127,
      350,
      125,
      400,
      100,
      400,
      230,
      213,
      230,
    ]);

    for (final (x, y, h) in [
      (305.0, 140.0, 50.0),
      (292.0, 144.0, 27.0),
      (364.0, 130.0, 48.0),
      (376.0, 133.0, 67.0),
    ]) {
      _tree(c, x, y, h, hill);
    }

    _tower(c);
    for (final (x, y) in [
      (299.0, 133.0),
      (344.0, 124.0),
      (323.0, 143.0),
      (275.0, 152.0),
    ]) {
      _box(
        c,
        night ? const Color(0xff999ad2) : const Color(0xffffb788),
        x,
        y,
        14,
        12,
      );
      _box(c, hill, x + 14, y, 19, 12);
      _shape(c, _tile, [
        x - 2,
        y,
        x + 7,
        y - 9,
        x + 26,
        y - 9,
        x + 34,
        y,
        x + 15,
        y,
      ]);
      _box(c, _ink, x + 5, y + 4, 3, 8);
      _box(c, _lit, x + 18, y + 3, 3, 4);
      _box(c, _lit, x + 25, y + 3, 3, 4);
    }

    c.drawPath(
      Path()
        ..moveTo(-400, 170)
        ..lineTo(110, 170)
        ..cubicTo(217, 202, 266, 160, 316, 151)
        ..quadraticBezierTo(366, 149, 400, 116)
        ..lineTo(400, 240)
        ..lineTo(-400, 240)
        ..close(),
      _fill(_ink),
    );

    for (final (x, y, h) in [
      (358.0, 160.0, 51.0),
      (374.0, 161.0, 73.0),
      (388.0, 152.0, 45.0),
      (282.0, 169.0, 29.0),
      (265.0, 174.0, 20.0),
    ]) {
      _tree(c, x, y, h, _ink);
    }
  }

  void _tree(Canvas c, double x, double y, double height, Color color) {
    final w = height * .13;
    c.drawOval(
      Rect.fromCenter(
        center: Offset(x, y - height / 2),
        width: w * 2,
        height: height,
      ),
      _fill(color),
    );
    _box(c, color, x - 1, y - 6, 2, 10);
  }

  void _tower(Canvas c) {
    const shadow = Color(0xff55458a);
    final wall = night ? const Color(0xff9a99d1) : const Color(0xffffd09a);

    c.save();
    c.translate(326, 0);
    _box(c, wall, -14, 69, 28, 67);
    _box(c, shadow, 14, 69, 9, 67);
    _box(c, _ink, -17, 65, 43, 5);
    _box(c, _ink, -12, 48, 33, 18);
    _box(c, wall, -12, 48, 3, 17);
    _box(c, wall, 10, 48, 3, 17);
    _box(c, shadow, 18, 48, 3, 17);

    c.drawPath(
      Path()
        ..moveTo(-6, 62)
        ..quadraticBezierTo(-4, 61, -4, 57)
        ..arcToPoint(const Offset(5, 57), radius: const Radius.circular(4.5))
        ..quadraticBezierTo(5, 61, 7, 62)
        ..close(),
      _fill(_lit),
    );
    c.drawCircle(const Offset(.5, 63), 1.25, _fill(_lit));

    _shape(c, _tile, [-17, 48, 3, 16, 25, 48]);
    _shape(c, _ink, [3, 16, 25, 48, 14, 48]);
    _box(c, _ink, -17, 47, 42, 2);
    _line(c, _ink, const Offset(3, 10), const Offset(3, 19), 1);
    c.drawCircle(const Offset(3, 10), 2, _fill(_lit));

    for (final x in [-7.0, 0.0, 7.0]) {
      _box(c, shadow, x - 1.5, 104, 3, 11);
    }
    _box(c, _ink, -16, 97, 41, 2);
    _box(c, _ink, -4, 122, 8, 14);

    const center = Offset(0, 83.5);
    c.drawCircle(center, 11, _fill(_ink));
    c.drawCircle(center, 9, _fill(_pearl));

    final hour = (time?.hour ?? 10) % 12;
    final minute = time?.minute ?? 10;
    for (final (turn, length) in [
      ((hour + minute / 60) / 12, 5.0),
      (minute / 60, 7.0),
    ]) {
      final angle = (turn - .25 - (1 - progress) * .22) * math.pi * 2;
      _line(
        c,
        _ink,
        center,
        center + Offset.fromDirection(angle, length),
        1.55,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_HarbourPainter old) =>
      old.night != night ||
      old.cover != cover ||
      old.time != time ||
      old.progress != progress ||
      old.voyage != voyage;
}
