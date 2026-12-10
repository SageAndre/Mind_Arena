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
      case ArtKind.chemistry:
        _chemistry(canvas);
      case ArtKind.physics:
        _physics(canvas);
      case ArtKind.biology:
        _biology(canvas);
      case ArtKind.health:
        _health(canvas);
      case ArtKind.computing:
        _computing(canvas);
      case ArtKind.commerce:
        _commerce(canvas);
      case ArtKind.accounting:
        _accounting(canvas);
      case ArtKind.business:
        _business(canvas);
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

  void _chemistry(Canvas c) {
    // A conical flask with liquid and rising bubbles.
    final glass = Path()
      ..moveTo(40, 12)
      ..lineTo(60, 12)
      ..lineTo(60, 38)
      ..lineTo(86, 84)
      ..quadraticBezierTo(90, 92, 80, 92)
      ..lineTo(20, 92)
      ..quadraticBezierTo(10, 92, 14, 84)
      ..lineTo(40, 38)
      ..close();
    c.drawPath(glass, fill(light));
    c.save();
    c.clipPath(glass);
    c.drawRect(const Rect.fromLTWH(0, 60, 100, 40), fill(color));
    c.restore();
    c.drawRRect(rr(34, 8, 32, 8, 4), fill(deep));
    c.drawCircle(const Offset(42, 76), 5, fill(white.withValues(alpha: 0.75)));
    c.drawCircle(const Offset(58, 68), 3.5, fill(white.withValues(alpha: 0.6)));
    c.drawCircle(const Offset(74, 30), 6, fill(color));
    c.drawCircle(const Offset(84, 16), 4, fill(light));
  }

  void _physics(Canvas c) {
    // A horseshoe magnet with a wave of field lines.
    final arc = Rect.fromCircle(center: const Offset(42, 50), radius: 24);
    c.drawArc(
      arc,
      math.pi / 2,
      math.pi,
      false,
      stroke(color, 18)..strokeCap = StrokeCap.butt,
    );
    c.drawRRect(rr(42, 17, 22, 18, 3), fill(deep));
    c.drawRRect(rr(42, 65, 22, 18, 3), fill(light));
    c.drawRect(const Rect.fromLTWH(38, 17, 6, 18), fill(color));
    c.drawRect(const Rect.fromLTWH(38, 65, 6, 18), fill(color));
    final wave = Path()..moveTo(70, 34);
    for (var i = 0; i < 2; i++) {
      final y = 34.0 + i * 16;
      wave.quadraticBezierTo(80, y + 4, 74, y + 8);
      wave.quadraticBezierTo(68, y + 12, 78, y + 16);
    }
    c.drawPath(wave, stroke(color, 4));
    c.drawCircle(const Offset(88, 24), 5, fill(light));
    c.drawCircle(const Offset(88, 78), 4, fill(deep));
  }

  void _biology(Canvas c) {
    // A leaf with its veins and a small cell.
    final leaf = Path()
      ..moveTo(16, 86)
      ..cubicTo(10, 40, 46, 10, 88, 12)
      ..cubicTo(90, 54, 60, 90, 16, 86)
      ..close();
    c.drawPath(leaf, fill(color));
    final vein = stroke(white.withValues(alpha: 0.7), 3.5);
    c.drawLine(const Offset(18, 84), const Offset(80, 20), vein);
    for (final (x, y, dx, dy) in [
      (38.0, 64.0, -4.0, -20.0),
      (52.0, 50.0, -2.0, -22.0),
      (38.0, 64.0, 20.0, 6.0),
      (52.0, 50.0, 22.0, 4.0),
    ]) {
      c.drawLine(Offset(x, y), Offset(x + dx, y + dy), vein..strokeWidth = 2.5);
    }
    c.drawCircle(const Offset(80, 78), 12, fill(light));
    c.drawCircle(const Offset(80, 78), 5, fill(deep));
  }

  void _health(Canvas c) {
    // A heart crossed by a pulse line.
    final heart = Path()
      ..moveTo(50, 88)
      ..cubicTo(14, 62, 6, 40, 16, 26)
      ..cubicTo(26, 12, 44, 14, 50, 30)
      ..cubicTo(56, 14, 74, 12, 84, 26)
      ..cubicTo(94, 40, 86, 62, 50, 88)
      ..close();
    c.drawPath(heart, fill(color));
    c.drawCircle(const Offset(30, 32), 6, fill(white.withValues(alpha: 0.35)));
    final pulse = Path()
      ..moveTo(4, 54)
      ..lineTo(32, 54)
      ..lineTo(40, 40)
      ..lineTo(50, 68)
      ..lineTo(58, 48)
      ..lineTo(64, 54)
      ..lineTo(96, 54);
    c.drawPath(pulse, stroke(white, 5));
    c.drawPath(pulse, stroke(deep, 2.5));
  }

  void _computing(Canvas c) {
    // A monitor showing code brackets.
    c.drawRRect(rr(8, 14, 84, 58, 8), fill(color));
    c.drawRRect(rr(15, 21, 70, 44, 4), fill(light));
    final code = stroke(deep, 5);
    c.drawPath(
      Path()
        ..moveTo(38, 32)
        ..lineTo(28, 43)
        ..lineTo(38, 54),
      code,
    );
    c.drawPath(
      Path()
        ..moveTo(62, 32)
        ..lineTo(72, 43)
        ..lineTo(62, 54),
      code,
    );
    c.drawLine(const Offset(54, 30), const Offset(46, 56), stroke(color, 4));
    c.drawRRect(rr(42, 72, 16, 10, 2), fill(deep));
    c.drawRRect(rr(26, 82, 48, 7, 3.5), fill(deep));
  }

  void _commerce(Canvas c) {
    // A shopping bag with a price tag.
    c.drawPath(
      Path()
        ..moveTo(36, 30)
        ..cubicTo(36, 8, 64, 8, 64, 30),
      stroke(deep, 6),
    );
    c.drawRRect(rr(16, 28, 68, 62, 10), fill(color));
    c.drawRRect(rr(16, 28, 68, 12, 6), fill(light));
    c.drawCircle(const Offset(36, 34), 4, fill(deep));
    c.drawCircle(const Offset(64, 34), 4, fill(deep));
    final tag = Path()
      ..moveTo(58, 56)
      ..lineTo(84, 56)
      ..lineTo(94, 68)
      ..lineTo(84, 80)
      ..lineTo(58, 80)
      ..close();
    c.drawPath(tag, fill(white.withValues(alpha: 0.92)));
    c.drawCircle(const Offset(84, 68), 3.5, fill(color));
    c.drawRRect(rr(63, 65, 14, 6, 3), fill(deep));
  }

  void _accounting(Canvas c) {
    // A calculator beside a stack of coins.
    c.drawRRect(rr(10, 8, 54, 84, 9), fill(color));
    c.drawRRect(rr(18, 16, 38, 18, 4), fill(light));
    c.drawRRect(rr(38, 22, 14, 6, 3), fill(deep));
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 3; k++) {
        c.drawRRect(
          rr(18 + k * 13.5, 42 + r * 15, 11, 11, 3),
          fill(white.withValues(alpha: k == 2 && r == 2 ? 0.95 : 0.55)),
        );
      }
    }
    for (var i = 0; i < 4; i++) {
      final y = 84.0 - i * 9;
      c.drawOval(
        Rect.fromLTWH(66, y - 6, 28, 12),
        fill(i.isEven ? deep : light),
      );
    }
    c.drawOval(const Rect.fromLTWH(66, 51, 28, 12), fill(color));
  }

  void _business(Canvas c) {
    // A briefcase with a rising bar chart above it.
    for (final (x, h) in [(56.0, 14.0), (68.0, 22.0), (80.0, 32.0)]) {
      c.drawRRect(rr(x, 40 - h, 9, h, 3), fill(x == 80 ? color : light));
    }
    c.drawPath(
      Path()
        ..moveTo(52, 24)
        ..lineTo(66, 14)
        ..lineTo(76, 18)
        ..lineTo(92, 4),
      stroke(deep, 3.5),
    );
    c.drawRRect(rr(30, 40, 30, 14, 6), stroke(deep, 6));
    c.drawRRect(rr(8, 48, 84, 44, 9), fill(color));
    c.drawRRect(rr(8, 62, 84, 5, 2), fill(deep));
    c.drawRRect(rr(42, 58, 16, 13, 3), fill(light));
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
