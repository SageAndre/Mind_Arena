import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';

/// Centres page content and caps its width on tablets and wide screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
      // Full width up to the cap, so content stays left-aligned.
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Scrollable tab page with consistent gutters and room for the nav bar.
/// Sections arrive with a short staggered entrance the first time the page
/// is shown.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.children, this.onRefresh});
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        MediaQuery.paddingOf(context).top + Space.l,
        Space.page,
        kNavClearance + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final (i, c) in children.indexed)
          Reveal(
            index: i,
            child: ContentWidth(child: c),
          ),
      ],
    );
    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

/// Large page title with an optional eyebrow line and trailing widget.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(eyebrow!.toUpperCase(), style: context.type.labelMedium),
                  const SizedBox(height: Space.xs),
                ],
                Text(title, style: context.type.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    subtitle!,
                    style: context.type.bodyMedium!.copyWith(
                      color: context.arena.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: Space.m), trailing!],
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.caption,
    this.trailing,
    this.top = Space.xxxl,
  });

  final String title;
  final String? caption;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: Space.m),
      child: Row(
        // A trailing button lines up with a one-line title; with a caption
        // it sits at the bottom, beside the caption.
        crossAxisAlignment: caption == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.titleLarge),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(caption!, style: context.type.bodySmall),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// The quiet label at the right of a [SectionHeader].
class SectionNote extends StatelessWidget {
  const SectionNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // Leaves room for the title on narrow phones and with large text.
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * 0.45,
    ),
    child: Text(
      text,
      textAlign: TextAlign.end,
      style: context.type.titleSmall!.copyWith(color: context.arena.textMuted),
    ),
  );
}

/// 1284 → "1,284".
String formatNumber(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+$)'),
  (_) => ',',
);

/// Shown in place of ranked details that have not loaded: loading, or a
/// retry when offline.
class RankedUnavailable extends StatelessWidget {
  const RankedUnavailable({
    super.key,
    required this.failed,
    required this.onRetry,
  });

  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => failed
      ? Panel(
          onTap: onRetry,
          child: Text(
            'Ranked details need a connection. Tap to try again.',
            style: context.type.bodySmall,
          ),
        )
      : const LoadingState();
}

/// Scales its child down slightly while pressed, for tactile tiles.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: Motion.duration(context, Motion.quick),
          curve: Motion.ease,
          child: widget.child,
        ),
      ),
    );
  }
}

/// The standard card: a borderless rounded surface. Pass [borderColor] for
/// an outline.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.l),
    this.color,
    this.borderColor,
    this.radius = Radii.xl,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    // Material (not a decorated box) so ink ripples from ListTiles and
    // InkWells inside the panel stay visible.
    final box = Material(
      color: color ?? t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: borderColor == null
            ? BorderSide.none
            : BorderSide(color: borderColor!),
      ),
      child: Padding(padding: padding, child: child),
    );
    return onTap == null ? box : Pressable(onTap: onTap, child: box);
  }
}

/// Small rounded label.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.color, this.icon, this.solid = false});

  final String label;
  final Color? color;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final c = color ?? t.accent;
    final fg = solid ? Colors.white : t.ink(c);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: solid ? c : t.tint(c),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelSmall!.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline stat: icon, value and label. Scales down instead of overflowing.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.color,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: t.ink(color ?? t.accent)),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: context.type.titleLarge),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.bodySmall,
        ),
      ],
    );
  }
}

/// Animated circular progress with optional centre content.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.color,
    this.size = 64,
    this.stroke = 7,
    this.child,
    this.trackColor,
  });

  /// 0..1, or null to draw only the track.
  final double? value;
  final Color color;
  final double size;
  final double stroke;
  final Widget? child;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final track = trackColor ?? context.arena.tint(color, 1.2);
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (value ?? 0).clamp(0, 1)),
        duration: Motion.duration(context, Motion.fill),
        curve: Motion.ease,
        builder: (context, v, child) => CustomPaint(
          painter: _RingPainter(v, color, track, stroke),
          child: child,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);
  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// Animated horizontal progress bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 8,
    this.trackColor,
  });

  final double value;
  final Color? color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0, 1)),
          duration: Motion.duration(context, Motion.fill),
          curve: Motion.ease,
          builder: (context, v, _) => Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: trackColor ?? t.surfaceAlt),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color ?? t.accent,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Initials avatar with a colour picked consistently from the name.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.color,
    this.ring = false,
  });

  final String name;
  final double size;
  final Color? color;
  final bool ring;

  static const _palette = [
    Brand.blue,
    Brand.teal,
    Brand.coral,
    Brand.sky,
    Color(0xFFD9A030),
  ];

  static Color colorFor(String name) =>
      _palette[name.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length];

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts.last[0] : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? colorFor(name);
    return Container(
      width: size,
      height: size,
      padding: ring ? const EdgeInsets.all(3) : null,
      decoration: ring
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c, width: 2.5),
            )
          : null,
      child: Container(
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(
          _initials,
          style: TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * (ring ? 0.30 : 0.36),
          ),
        ),
      ),
    );
  }
}

/// Animated pill-shaped segmented control.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.values,
    required this.labelOf,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final List<T> values;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final index = values.indexOf(selected);
    final h = compact ? 40.0 : 52.0;
    return Container(
      height: h,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(h),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / values.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: Motion.duration(context, Motion.standard),
                curve: Curves.easeOutCubic,
                left: w * index,
                width: w,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.accentFill,
                    borderRadius: BorderRadius.circular(h),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final v in values)
                    Expanded(
                      child: Semantics(
                        selected: v == selected,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(v),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: Motion.duration(
                                context,
                                Motion.standard,
                              ),
                              style:
                                  (compact
                                          ? context.type.titleSmall!
                                          : context.type.labelLarge!)
                                      .copyWith(
                                        color: v == selected
                                            ? Colors.white
                                            : t.textMuted,
                                      ),
                              child: Text(
                                labelOf(v),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Friendly placeholder for empty lists and first-time states.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: t.tint(t.accent),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: t.accent, size: 30),
          ),
          const SizedBox(height: Space.l),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.type.titleMedium,
          ),
          const SizedBox(height: Space.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.type.bodySmall,
          ),
          if (action != null) ...[const SizedBox(height: Space.l), action!],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.wifi_off_rounded,
    title: 'Something went wrong',
    message: message,
    action: OutlinedButton.icon(
      onPressed: onRetry,
      icon: const Icon(Icons.refresh_rounded),
      label: const Text('Try again'),
    ),
  );
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label});
  final String? label;

  @override
  // Centred in the whole space on a full screen, one row tall in a list.
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xxxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          if (label != null) ...[
            const SizedBox(height: Space.m),
            Text(label!, style: context.type.bodySmall),
          ],
        ],
      ),
    ),
  );
}

/// A consistent confirmation dialog. Returns true when confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final t = context.arena;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(
        Space.xxl,
        0,
        Space.xxl,
        Space.xl,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          style: TextButton.styleFrom(foregroundColor: t.textMuted),
          child: Text(cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 46),
            backgroundColor: destructive ? t.wrongInk : null,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Shown wherever players or opponents come from the on-device simulation,
/// so they are never presented as real students.
class SimulatedNotice extends StatelessWidget {
  const SimulatedNotice(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: t.textMuted),
        const SizedBox(width: 6),
        Expanded(child: Text(message, style: context.type.bodySmall)),
      ],
    );
  }
}
