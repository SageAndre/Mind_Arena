import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating bottom navigation. The active destination expands into a tinted
/// pill with its label; the others show icons only, with labels kept for
/// screen readers.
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
    // A soft fade of the page background behind the bar, so scrolled
    // content doesn't show through below and around it.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.background.withValues(alpha: 0), t.background],
          stops: const [0, 0.45],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          Space.l,
          Space.l,
          Space.l,
          bottom > 0 ? bottom : Space.l,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(Radii.xl),
                border: Border.all(color: t.border),
                boxShadow: [
                  BoxShadow(
                    color: t.shadow,
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      flex: i == selected ? 5 : 3,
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: Motion.duration(context, Motion.standard),
            curve: Curves.easeOutCubic,
            height: 46,
            padding: EdgeInsets.symmetric(horizontal: active ? 12 : 0),
            decoration: BoxDecoration(
              color: active ? t.tint(t.accent, 1.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(Radii.lg),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(active ? item.activeIcon : item.icon, color: fg, size: 24),
                Flexible(
                  child: AnimatedSize(
                    duration: Motion.duration(context, Motion.standard),
                    curve: Curves.easeOutCubic,
                    child: active
                        ? Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: context.type.titleSmall!.copyWith(
                                color: fg,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
