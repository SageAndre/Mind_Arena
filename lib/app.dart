import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';

import 'core/motion.dart';
import 'core/theme.dart';
import 'screens/arena_screen.dart';
import 'screens/home_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'services/app_state.dart';
import 'widgets/nav_bar.dart';
import 'widgets/shell_scope.dart';

class MindArenaApp extends StatelessWidget {
  const MindArenaApp({super.key, required this.state});
  final AppState state;

  static final _light = buildArenaTheme(Brightness.light);
  static final _dark = buildArenaTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      // Only the theme choice rebuilds the app; profile changes rebuild the
      // screens that read them through AppScope.
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: state.themeModeListenable,
        builder: (context, mode, _) => MaterialApp(
          title: 'Mind Arena',
          debugShowCheckedModeBanner: false,
          theme: _light,
          darkTheme: _dark,
          themeMode: mode,
          home: const _Root(),
        ),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!app.isOnboarded) return const OnboardingScreen();
    // Profiles from before level and subjects existed fill them in once.
    if (app.needsDetails) return const OnboardingScreen(completing: true);
    return const AppShell();
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  int _tab = 0;

  // Drives the fade-through between tabs. Pages stay alive in the
  // IndexedStack, so each keeps its scroll position.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: Motion.standard,
    value: 1,
  );

  static const _pages = [
    HomeScreen(),
    LearnScreen(),
    ArenaScreen(),
    LeaderboardScreen(),
    ProfileScreen(),
  ];

  static const _items = [
    NavItem('Home', Icons.home_outlined, Icons.home_rounded),
    NavItem('Learn', Icons.auto_stories_outlined, Icons.auto_stories_rounded),
    NavItem(
      'Arena',
      Icons.sports_esports_outlined,
      Icons.sports_esports_rounded,
    ),
    NavItem('Ranks', Icons.leaderboard_outlined, Icons.leaderboard_rounded),
    NavItem('Profile', Icons.person_outline_rounded, Icons.person_rounded),
  ];

  void _goTo(int i) {
    if (i == _tab) return;
    Motion.selectionTick();
    setState(() => _tab = i);
    if (Motion.reduced(context)) {
      _fade.value = 1;
    } else {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ShellScope(
      goTo: _goTo,
      child: Scaffold(
        extendBody: true,
        body: FadeThroughTransition(
          animation: _fade,
          secondaryAnimation: kAlwaysDismissedAnimation,
          fillColor: Colors.transparent,
          child: IndexedStack(index: _tab, children: _pages),
        ),
        bottomNavigationBar: ArenaNavBar(
          items: _items,
          selected: _tab,
          onSelected: _goTo,
        ),
      ),
    );
  }
}
