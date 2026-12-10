import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/theme.dart';
import 'art.dart';
import 'ui.dart';

/// Hero picture for the daily challenge: two peaks, a flag on the summit
/// and the sun behind it. Drawn on the card's [ArenaTokens.hero] fill.
class ClimbScene extends StatelessWidget {
  const ClimbScene({super.key, this.height = 170});
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _ClimbPainter(context.arena.heroBand)),
    ),
  );
}

class _ClimbPainter extends CustomPainter {
  _ClimbPainter(this.ground);
  final Color ground;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Paint()..isAntiAlias = true;
    final peakX = w * 0.63, peakY = h * 0.38;

    // Sun, partly behind the summit.
    p.color = const Color(0xFFFFC857);
    canvas.drawCircle(Offset(w * 0.83, h * 0.30), h * 0.25, p);

    // Back peak (left), then the main peak.
    p.color = const Color(0xFF6EB2FF);
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.70)
        ..lineTo(w * 0.20, h * 0.42)
        ..lineTo(w * 0.42, h * 0.78)
        ..lineTo(0, h)
        ..close(),
      p,
    );
    p.color = Brand.ice;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.20, h)
        ..lineTo(peakX, peakY)
        ..lineTo(w, h * 0.80)
        ..lineTo(w, h)
        ..close(),
      p,
    );

    // Flag on the summit.
    p.color = Colors.white;
    final poleTop = peakY - h * 0.30;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(peakX - 2.5, poleTop, peakX + 2.5, peakY + 2),
        const Radius.circular(2),
      ),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(peakX, poleTop)
        ..lineTo(peakX + h * 0.27, poleTop + h * 0.10)
        ..lineTo(peakX, poleTop + h * 0.19)
        ..close(),
      p,
    );

    // A couple of stars, and the ground line.
    canvas.drawCircle(Offset(w * 0.04, h * 0.32), 5, p);
    canvas.drawCircle(Offset(w * 0.34, h * 0.20), 4, p);
    p.color = ground;
    canvas.drawRect(Rect.fromLTRB(0, h - 5, w, h), p);
  }

  @override
  bool shouldRepaint(_ClimbPainter old) => old.ground != ground;
}

/// Hero picture for duels: two players facing off across a lightning bolt,
/// inside rings that suggest a search.
class DuelScene extends StatelessWidget {
  const DuelScene({super.key, this.height = 186});
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _DuelPainter()),
    ),
  );
}

class _DuelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.height * 0.42;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 2;
    canvas.drawCircle(c, r * 1.0, ring);
    ring.color = Colors.white.withValues(alpha: 0.22);
    canvas.drawCircle(c, r * 1.55, ring);

    final gap = r * 1.15;
    _player(canvas, c.translate(-gap, 0), r * 0.62, Brand.ice);
    _player(canvas, c.translate(gap, 0), r * 0.62, const Color(0xFFFFC857));
    _bolt(canvas, c, r * 0.62, Colors.white);
  }

  static void _player(Canvas canvas, Offset c, double r, Color fill) {
    final p = Paint()..color = fill;
    canvas.drawCircle(c, r, p);
    p.color = Brand.navy;
    canvas.drawCircle(c.translate(0, -r * 0.22), r * 0.28, p);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 0.5, c.dy + r * 0.55)
        ..arcToPoint(
          Offset(c.dx + r * 0.5, c.dy + r * 0.55),
          radius: Radius.circular(r * 0.5),
        )
        ..close(),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DuelPainter old) => false;
}

/// A lightning bolt centred on [c], about [h] tall.
void _bolt(Canvas canvas, Offset c, double h, Color color) {
  final u = h / 2;
  canvas.drawPath(
    Path()
      ..moveTo(c.dx + u * 0.20, c.dy - u)
      ..lineTo(c.dx - u * 0.55, c.dy + u * 0.12)
      ..lineTo(c.dx - u * 0.02, c.dy + u * 0.12)
      ..lineTo(c.dx - u * 0.22, c.dy + u)
      ..lineTo(c.dx + u * 0.55, c.dy - u * 0.15)
      ..lineTo(c.dx + u * 0.02, c.dy - u * 0.15)
      ..close(),
    Paint()..color = color,
  );
}

/// Small duel mark for tiles: two overlapping players' circles and a bolt.
class DuelMark extends StatelessWidget {
  const DuelMark({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size * 1.45,
      height: size,
      child: CustomPaint(painter: _DuelMarkPainter()),
    ),
  );
}

class _DuelMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.height / 2;
    final p = Paint()..color = Brand.ice;
    canvas.drawCircle(Offset(r, r), r, p);
    p.color = const Color(0xFFFFC857);
    canvas.drawCircle(Offset(s.width - r, r), r, p);
    _bolt(canvas, Offset(s.width / 2, r), s.height * 0.8, Brand.navy);
  }

  @override
  bool shouldRepaint(_DuelMarkPainter old) => false;
}

/// Three rising bars, for the rank tile.
class RankMark extends StatelessWidget {
  const RankMark({super.key, this.height = 40});
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    Widget bar(double f, Color c) => Container(
      width: height * 0.36,
      height: height * f,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(height * 0.08),
      ),
    );
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: height * 0.1,
        children: [
          bar(0.62, const Color(0xFF6EB2FF)),
          bar(1, t.accentFill),
          bar(0.45, Brand.ice),
        ],
      ),
    );
  }
}

/// An illustration on a plain disc: white in light mode, a darker well in
/// dark mode. Used on the calm tinted tiles.
class ArtDisc extends StatelessWidget {
  const ArtDisc({
    super.key,
    required this.kind,
    required this.color,
    this.size = 56,
  });

  final ArtKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.isDark ? t.background.withValues(alpha: 0.55) : t.surface,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: ArenaArt(kind: kind, color: color, size: size * 0.7),
    );
  }
}

/// A hexagonal badge. Earned badges are filled with [color] and show
/// [icon]; locked ones are a quiet hexagon with a padlock.
class HexBadge extends StatelessWidget {
  const HexBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.earned,
    this.size = 64,
  });

  final IconData icon;
  final Color color;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final fill = earned ? color : t.tileBlue;
    // Dark glyph on light fills, white on deep ones.
    final glyph = !earned
        ? t.textMuted
        : fill.computeLuminance() > 0.4
        ? Brand.navy
        : Colors.white;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HexPainter(fill),
        child: Center(
          child: Icon(
            earned ? icon : Icons.lock_rounded,
            color: glyph,
            size: size * 0.46,
          ),
        ),
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  _HexPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.shortestSide / 2;
    final path = Path();
    for (var i = 0; i < 6; i++) {
      // Flat sides left and right, points top and bottom.
      final a = math.pi / 3 * i - math.pi / 2;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HexPainter old) => old.color != color;
}

/// An illustrated card: a picture on the hero blue, then a darker band with
/// a title, a detail line and one pill action.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.scene,
    required this.title,
    required this.subtitle,
    required this.action,
    this.footer,
  });

  final Widget scene;
  final String title;
  final String subtitle;
  final Widget action;

  /// Extra detail under the title row, inside the band.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.hero,
        borderRadius: BorderRadius.circular(Radii.xl + 4),
      ),
      child: Column(
        children: [
          scene,
          Container(
            color: t.heroBand,
            padding: const EdgeInsets.fromLTRB(
              Space.xxl,
              Space.xl,
              Space.xl,
              Space.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: context.type.titleLarge!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: context.type.bodyMedium!.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    action,
                  ],
                ),
                if (footer != null) ...[
                  const SizedBox(height: Space.l),
                  footer!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White pill button for hero cards, with navy text.
class HeroButton extends StatelessWidget {
  const HeroButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Brand.navy,
      minimumSize: const Size(88, 52),
      padding: const EdgeInsets.symmetric(horizontal: Space.l),
      textStyle: context.type.titleMedium,
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

/// A calm tinted tile: illustration on a disc, a title and one detail line.
/// Place it where its height is bounded (rows of tiles use
/// [IntrinsicHeight]): the text sits at the bottom, so neighbours line up.
class NextTile extends StatelessWidget {
  const NextTile({
    super.key,
    required this.index,
    required this.art,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.footer,
    this.semanticLabel,
    this.eyebrow,
    this.compact = false,
  });

  /// Small uppercase line above the title.
  final String? eyebrow;

  /// Tighter padding and a smaller disc, for horizontal strips.
  final bool compact;

  /// Position among neighbouring tiles, which alternate fills.
  final int index;
  final ArtKind art;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Shown under the title in place of, or after, the subtitle.
  final Widget? footer;

  /// What a screen reader says; defaults to the title and subtitle.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel ?? [?eyebrow, title, ?subtitle].join(', '),
      child: Container(
        padding: EdgeInsets.all(compact ? Space.m : Space.xl),
        decoration: BoxDecoration(
          color: t.tile(index),
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArtDisc(kind: art, color: color, size: compact ? 44 : 52),
              SizedBox(height: compact ? Space.s : Space.xl),
              const Spacer(),
              if (eyebrow != null)
                Text(
                  eyebrow!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelSmall!.copyWith(
                    color: t.accent,
                    letterSpacing: 1.2,
                  ),
                ),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleMedium,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall,
                ),
              ],
              if (footer != null) ...[const SizedBox(height: Space.m), footer!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A translucent white chip for hero bands.
class HeroChip extends StatelessWidget {
  const HeroChip({super.key, required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(100),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.white),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.labelSmall!.copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}
