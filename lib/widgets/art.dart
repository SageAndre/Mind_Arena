import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/theme.dart';

/// Mind Arena's original illustration set: geometric compositions drawn in
/// code so they stay crisp at any size and adapt to both themes.
class ArenaArt extends StatelessWidget {
  const ArenaArt({
    super.key,
    required this.kind,
    required this.color,
    this.size = 64,
    this.onDark = false,
  });

  final ArtKind kind;
  final Color color;
  final double size;

  /// Set when drawn on a saturated background (hero panels): highlight
  /// shapes then use white instead of a pale tint.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _ArtPainter(kind, color, onDark || context.arena.isDark),
        ),
      ),
    );
  }
}

/// An illustration on a softly tinted, rounded plate.
class ArtTile extends StatelessWidget {
  const ArtTile({
    super.key,
    required this.kind,
    required this.color,
    this.size = 56,
    this.radius = Radii.md,
  });

  final ArtKind kind;
  final Color color;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.arena.tint(color, 1.1),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: ArenaArt(kind: kind, color: color, size: size * 0.78),
    );
  }
}

/// The Mind Arena mark: a hexagonal arena with three connected thought nodes.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) =>
      ArenaArt(kind: ArtKind.brand, color: context.arena.accent, size: size);
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.kind, this.color, this.dark);

  final ArtKind kind;
  final Color color;
  final bool dark;

  late final Color light = Color.lerp(color, Colors.white, dark ? 0.35 : 0.55)!;
  late final Color deep = Color.lerp(color, Colors.black, 0.22)!;
  static const white = Colors.white;

  Paint fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  RRect rr(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    switch (kind) {
      case ArtKind.math:
        _math(canvas);
      case ArtKind.science:
        _science(canvas);
      case ArtKind.english:
        _english(canvas);
      case ArtKind.geography:
        _geography(canvas);
      case ArtKind.history:
        _history(canvas);
      case ArtKind.speedMath:
        _speedMath(canvas);
      case ArtKind.memoryGrid:
        _memoryGrid(canvas);
      case ArtKind.stoneDuel:
        _stoneDuel(canvas);
      case ArtKind.liveDuel:
        _liveDuel(canvas);
      case ArtKind.quiz:
        _quiz(canvas);
      case ArtKind.daily:
        _daily(canvas);
      case ArtKind.studySkills:
        _studySkills(canvas);
      case ArtKind.brand:
        _brand(canvas);
    }
    canvas.restore();
  }

  void _plus(Canvas c, Offset o, double s, Paint p) {
    c.drawRRect(rr(o.dx - s / 2, o.dy - s / 7, s, s * 2 / 7, s / 7), p);
    c.drawRRect(rr(o.dx - s / 7, o.dy - s / 2, s * 2 / 7, s, s / 7), p);
  }

  void _math(Canvas c) {
    c.drawCircle(const Offset(38, 60), 27, fill(light));
    final tri = Path()
      ..moveTo(60, 14)
      ..lineTo(92, 74)
      ..lineTo(28, 74)
      ..close();
    c.drawPath(tri, fill(color));
    c.drawCircle(const Offset(60, 56), 9, fill(white.withValues(alpha: 0.9)));
    _plus(c, const Offset(20, 22), 16, fill(deep));
    c.drawRRect(rr(70, 82, 22, 6, 3), fill(deep));
  }

  void _science(Canvas c) {
    const center = Offset(50, 50);
    for (final a in [0.0, math.pi / 3, -math.pi / 3]) {
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(a);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 86, height: 32),
        stroke(a == 0 ? color : light, 5),
      );
      c.restore();
    }
    c.drawCircle(center, 12, fill(deep));
    c.drawCircle(
      center + const Offset(-3, -3),
      4,
      fill(white.withValues(alpha: 0.8)),
    );
    c.drawCircle(const Offset(91, 50), 6, fill(color));
    c.drawCircle(const Offset(28, 14), 5, fill(light));
  }

  void _english(Canvas c) {
    // Two speech-quote marks above lines of text.
    void quote(Offset o, Color col) {
      c.drawCircle(o, 12, fill(col));
      final tail = Path()
        ..moveTo(o.dx - 12, o.dy)
        ..quadraticBezierTo(o.dx - 12, o.dy + 22, o.dx + 6, o.dy + 26)
        ..lineTo(o.dx + 4, o.dy + 18)
        ..quadraticBezierTo(o.dx - 2, o.dy + 14, o.dx, o.dy + 10)
        ..close();
      c.drawPath(tail, fill(col));
    }

    quote(const Offset(28, 26), color);
    quote(const Offset(58, 26), light);
    c.drawRRect(rr(12, 66, 76, 8, 4), fill(deep));
    c.drawRRect(rr(12, 80, 52, 8, 4), fill(light));
    c.drawCircle(const Offset(84, 18), 5, fill(deep));
  }

  void _geography(Canvas c) {
    const o = Offset(48, 54);
    c.drawCircle(o, 36, fill(light));
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: 36)));
    // Continents as soft blobs.
    c.drawOval(
      Rect.fromCenter(center: const Offset(36, 44), width: 34, height: 22),
      fill(color),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(64, 72), width: 30, height: 24),
      fill(color),
    );
    c.restore();
    c.drawOval(
      Rect.fromCenter(center: o, width: 34, height: 72),
      stroke(white.withValues(alpha: 0.7), 2.5),
    );
    c.drawLine(
      const Offset(12, 54),
      const Offset(84, 54),
      stroke(white.withValues(alpha: 0.7), 2.5),
    );
    // Location pin.
    final pin = Path()
      ..moveTo(78, 34)
      ..cubicTo(64, 20, 70, 4, 82, 4)
      ..cubicTo(94, 4, 100, 20, 86, 34)
      ..lineTo(82, 40)
      ..close();
    c.drawPath(pin, fill(deep));
    c.drawCircle(const Offset(82, 17), 5, fill(white));
  }

  void _history(Canvas c) {
    c.drawCircle(const Offset(74, 26), 18, fill(light));
    final roof = Path()
      ..moveTo(50, 12)
      ..lineTo(88, 34)
      ..lineTo(12, 34)
      ..close();
    c.drawPath(roof, fill(deep));
    c.drawRRect(rr(14, 36, 72, 6, 2), fill(color));
    for (final x in [20.0, 42.0, 64.0]) {
      c.drawRRect(rr(x, 46, 14, 34, 3), fill(color));
      c.drawRRect(
        rr(x + 4, 50, 3, 26, 1.5),
        fill(white.withValues(alpha: 0.35)),
      );
    }
    c.drawRRect(rr(10, 82, 80, 8, 3), fill(deep));
  }

  void _speedMath(Canvas c) {
    // Motion trails.
    for (final (y, w) in [(30.0, 26.0), (50.0, 18.0), (70.0, 24.0)]) {
      c.drawRRect(rr(6, y, w, 6, 3), fill(light));
    }
    final bolt = Path()
      ..moveTo(62, 6)
      ..lineTo(34, 54)
      ..lineTo(54, 54)
      ..lineTo(44, 94)
      ..lineTo(80, 40)
      ..lineTo(58, 40)
      ..close();
    c.drawPath(bolt, fill(color));
    c.drawPath(
      Path()
        ..moveTo(62, 6)
        ..lineTo(34, 54)
        ..lineTo(44, 54)
        ..close(),
      fill(white.withValues(alpha: 0.35)),
    );
    _plus(c, const Offset(86, 16), 14, fill(deep));
    // × sign.
    c.save();
    c.translate(86, 78);
    c.rotate(math.pi / 4);
    _plus(c, Offset.zero, 14, fill(deep));
    c.restore();
  }

  void _memoryGrid(Canvas c) {
    const lit = {0, 4, 5, 7};
    const cell = 26.0, gap = 7.0, start = 8.0;
    for (var i = 0; i < 9; i++) {
      final x = start + (i % 3) * (cell + gap);
      final y = start + (i ~/ 3) * (cell + gap);
      final on = lit.contains(i);
      c.drawRRect(
        rr(x, y, cell, cell, 7),
        fill(on ? (i == 4 ? deep : color) : light.withValues(alpha: 0.55)),
      );
      if (i == 4) {
        // Sparkle on the centre tile.
        final cx = x + cell / 2, cy = y + cell / 2;
        final s = Path()
          ..moveTo(cx, cy - 8)
          ..quadraticBezierTo(cx, cy, cx + 8, cy)
          ..quadraticBezierTo(cx, cy, cx, cy + 8)
          ..quadraticBezierTo(cx, cy, cx - 8, cy)
          ..quadraticBezierTo(cx, cy, cx, cy - 8)
          ..close();
        c.drawPath(s, fill(white));
      }
    }
  }

  void _stoneDuel(Canvas c) {
    void stone(double x, double y, double w, double h, Color col) {
      final r = Rect.fromLTWH(x, y, w, h);
      c.drawOval(r, fill(col));
      c.drawOval(
        Rect.fromLTWH(x + w * 0.18, y + h * 0.16, w * 0.3, h * 0.22),
        fill(white.withValues(alpha: 0.35)),
      );
    }

    c.drawRRect(rr(6, 86, 88, 6, 3), fill(light));
    stone(8, 60, 30, 26, deep);
    stone(36, 58, 30, 28, color);
    stone(64, 62, 28, 24, deep);
    stone(22, 34, 28, 26, color);
    stone(50, 36, 28, 24, light);
    stone(36, 10, 28, 26, color);
  }

  void _liveDuel(Canvas c) {
    c.drawCircle(const Offset(34, 50), 28, fill(color));
    c.drawCircle(const Offset(66, 50), 28, fill(light));
    final overlap = Path.combine(
      PathOperation.intersect,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(34, 50), radius: 28)),
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(66, 50), radius: 28)),
    );
    c.drawPath(overlap, fill(deep));
    final bolt = Path()
      ..moveTo(54, 30)
      ..lineTo(42, 52)
      ..lineTo(51, 52)
      ..lineTo(46, 70)
      ..lineTo(60, 46)
      ..lineTo(51, 46)
      ..close();
    c.drawPath(bolt, fill(white));
    c.drawCircle(const Offset(14, 16), 4, fill(color));
    c.drawCircle(const Offset(88, 86), 5, fill(light));
  }

  void _quiz(Canvas c) {
    // Back bubble.
    c.drawRRect(rr(42, 8, 50, 40, 14), fill(light));
    c.drawPath(
      Path()
        ..moveTo(78, 44)
        ..lineTo(88, 58)
        ..lineTo(66, 46)
        ..close(),
      fill(light),
    );
    // Front bubble with a question mark.
    c.drawRRect(rr(8, 30, 62, 50, 16), fill(color));
    c.drawPath(
      Path()
        ..moveTo(20, 76)
        ..lineTo(14, 94)
        ..lineTo(36, 78)
        ..close(),
      fill(color),
    );
    c.drawArc(
      Rect.fromCircle(center: const Offset(39, 49), radius: 9),
      math.pi * 1.05,
      math.pi * 1.45,
      false,
      stroke(white, 5.5),
    );
    c.drawLine(const Offset(39, 58), const Offset(39, 62), stroke(white, 5.5));
    c.drawCircle(const Offset(39, 71), 3.4, fill(white));
    c.drawCircle(const Offset(58, 28), 3, fill(deep));
    c.drawCircle(const Offset(68, 28), 3, fill(deep));
    c.drawCircle(const Offset(78, 28), 3, fill(deep));
  }

  void _daily(Canvas c) {
    const o = Offset(50, 52);
    c.drawCircle(o, 40, fill(light.withValues(alpha: 0.5)));
    c.drawCircle(o, 29, fill(light));
    c.drawCircle(o, 18, fill(color));
    c.drawArc(
      Rect.fromCircle(center: o, radius: 40),
      -math.pi / 2,
      math.pi * 1.2,
      false,
      stroke(deep, 5),
    );
    // Star.
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 10.0 : 4.5;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = o + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    c.drawPath(star..close(), fill(white));
    c.drawCircle(
      o + Offset(math.cos(math.pi * 0.7) * 40, math.sin(math.pi * 0.7) * 40),
      6,
      fill(deep),
    );
  }

  void _studySkills(Canvas c) {
    final left = Path()
      ..moveTo(50, 30)
      ..quadraticBezierTo(30, 20, 8, 26)
      ..lineTo(8, 82)
      ..quadraticBezierTo(30, 76, 50, 86)
      ..close();
    final right = Path()
      ..moveTo(50, 30)
      ..quadraticBezierTo(70, 20, 92, 26)
      ..lineTo(92, 82)
      ..quadraticBezierTo(70, 76, 50, 86)
      ..close();
    c.drawPath(left, fill(color));
    c.drawPath(right, fill(light));
    for (final y in [42.0, 54.0, 66.0]) {
      c.drawLine(
        Offset(16, y),
        Offset(40, y + 2),
        stroke(white.withValues(alpha: 0.6), 3),
      );
      c.drawLine(
        Offset(60, y + 2),
        Offset(84, y),
        stroke(deep.withValues(alpha: 0.5), 3),
      );
    }
    _plus(c, const Offset(50, 12), 12, fill(deep));
  }

  void _brand(Canvas c) {
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final p = Offset(50 + math.cos(a) * 44, 50 + math.sin(a) * 44);
      i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
    }
    hex.close();
    c.drawPath(hex, fill(color));
    const a = Offset(34, 60), b = Offset(50, 32), d = Offset(66, 60);
    final link = stroke(white.withValues(alpha: 0.85), 5);
    c.drawLine(a, b, link);
    c.drawLine(b, d, link);
    c.drawLine(a, d, link);
    c.drawCircle(a, 8, fill(white));
    c.drawCircle(d, 8, fill(white));
    c.drawCircle(b, 9.5, fill(Brand.amber));
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.kind != kind || old.color != color || old.dark != dark;
}
