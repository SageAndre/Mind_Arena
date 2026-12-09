import 'package:material_ui/material_ui.dart';

/// Tab indices of the main shell.
abstract final class Tabs {
  static const home = 0;
  static const learn = 1;
  static const arena = 2;
  static const rankings = 3;
  static const profile = 4;
}

/// Lets screens inside the shell switch tabs (e.g. "View rankings").
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.goTo, required super.child});

  final ValueChanged<int> goTo;

  /// Null outside the main shell (e.g. in isolated widget tests).
  static ShellScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope old) => false;
}
