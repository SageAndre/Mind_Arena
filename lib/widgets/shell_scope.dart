import 'package:material_ui/material_ui.dart';

/// Tab indices of the main shell.
abstract final class Tabs {
  static const play = 0;
  static const rankings = 1;
  static const study = 2;
  static const profile = 3;
}

/// The boards on the Ranks tab.
enum RanksView {
  arena('Arena'),
  daily('Daily'),
  weekly('Weekly');

  const RanksView(this.label);
  final String label;
}

/// Lets screens inside the shell switch tabs (e.g. "View rankings").
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.goTo,
    required this.openRanks,
    required super.child,
  });

  final ValueChanged<int> goTo;

  /// Opens the Ranks tab on one board.
  final ValueChanged<RanksView> openRanks;

  /// Null outside the main shell (e.g. in isolated widget tests).
  static ShellScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope old) => false;
}
