import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';

/// The navigation glyphs, drawn as thin line icons.
enum NavGlyph { home, book, bolt, bars, person }

class NavItem {
  const NavItem(this.label, this.glyph);
  final String label;
  final NavGlyph glyph;
}

/// Flat bottom navigation across the full width. Every destination shows
/// its outline icon; the active one turns accent and shows its label
/// underneath. Labels of the others are kept for screen readers.
class ArenaNavBar extends StatelessWidget {
  const ArenaNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<NavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.isDark ? const Color(0xFF0E1C3D) : t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              height: kNavBarHeight,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavButton(
                        key: ValueKey('nav-${items[i].label}'),
                        item: items[i],
                        active: i == selected,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.item,
    required this.active,
    required this.onTap,
  });

  final NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final fg = active ? t.accent : t.textMuted;
    return Semantics(
      selected: active,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Glyph(glyph: item.glyph, color: fg),
            AnimatedSize(
              duration: Motion.duration(context, Motion.standard),
              curve: Motion.ease,
              child: active
                  ? Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: context.type.titleSmall!.copyWith(color: fg),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({required this.glyph, required this.color});
  final NavGlyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 28,
    child: CustomPaint(painter: _GlyphPainter(glyph, color)),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final NavGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24-unit grid, scaled to the box.
    final k = size.width / 24;
    canvas.scale(k);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (glyph) {
      case NavGlyph.home:
        canvas.drawPath(
          Path()
            ..moveTo(4, 10.5)
            ..lineTo(12, 3.8)
            ..lineTo(20, 10.5)
            ..lineTo(20, 20)
            ..lineTo(4, 20)
            ..close(),
          p,
        );
      case NavGlyph.book:
        canvas.drawPath(
          Path()
            ..moveTo(12, 6.5)
            ..cubicTo(9.5, 4.8, 6, 4.6, 3, 5.2)
            ..lineTo(3, 18.6)
            ..cubicTo(6, 18, 9.5, 18.3, 12, 20)
            ..cubicTo(14.5, 18.3, 18, 18, 21, 18.6)
            ..lineTo(21, 5.2)
            ..cubicTo(18, 4.6, 14.5, 4.8, 12, 6.5)
            ..lineTo(12, 20),
          p,
        );
      case NavGlyph.bolt:
        canvas.drawPath(
          Path()
            ..moveTo(13.5, 2.5)
            ..lineTo(4.5, 13.5)
            ..lineTo(11.5, 13.5)
            ..lineTo(10.5, 21.5)
            ..lineTo(19.5, 10.5)
            ..lineTo(12.5, 10.5)
            ..close(),
          p,
        );
      case NavGlyph.bars:
        canvas.drawLine(const Offset(6, 20), const Offset(6, 13), p);
        canvas.drawLine(const Offset(12, 20), const Offset(12, 5), p);
        canvas.drawLine(const Offset(18, 20), const Offset(18, 10), p);
      case NavGlyph.person:
        canvas.drawCircle(const Offset(12, 8), 4, p);
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 20.5)
            ..cubicTo(5.5, 16.5, 8.5, 14.5, 12, 14.5)
            ..cubicTo(15.5, 14.5, 18.5, 16.5, 19.5, 20.5),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
