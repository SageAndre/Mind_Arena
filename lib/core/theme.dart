import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';

/// Mind Arena design tokens.
///
/// Brand hues are fixed across themes. Everything that depends on light or
/// dark (surfaces, text, borders, the accent tone) lives in [ArenaTokens],
/// read with `context.arena`.
abstract final class Brand {
  static const blue = Color(0xFF1D6FE8);
  static const blueBright = Color(0xFF7FBBFF);

  /// Deep blue for feature cards that carry white text.
  static const navy = Color(0xFF0B3D91);
  static const coral = Color(0xFFF27679);
  static const amber = Color(0xFFF5B942);
  static const teal = Color(0xFF36B99A);

  /// Deeper teal and coral for solid fills that carry a white mark.
  static const tealDeep = Color(0xFF1B8A6F);
  static const coralDeep = Color(0xFFCF4448);

  /// Secondary hue used only where five distinct identities are needed
  /// (the five subjects).
  static const sky = Color(0xFF4C9BE8);
}

/// Spacing scale (logical pixels).
abstract final class Space {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// Horizontal page gutter.
  static const page = 20.0;
}

/// Corner radii. Kept to four steps so shapes stay consistent.
abstract final class Radii {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 22.0;
  static const xl = 28.0;
}

/// Height reserved under scrolling content for the floating navigation bar.
const double kNavClearance = 104;

/// Widest a page's content column grows on tablets and desktops.
const double kMaxContentWidth = 720;

@immutable
class ArenaTokens extends ThemeExtension<ArenaTokens> {
  const ArenaTokens({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.accentFill,
    required this.correct,
    required this.correctInk,
    required this.wrong,
    required this.wrongInk,
    required this.warning,
    required this.warningInk,
    required this.shadow,
  });

  final bool isDark;
  final Color background;
  final Color surface;

  /// Quiet fill for inset areas (tracks, idle options, inputs).
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textMuted;

  /// Accent for text, icons and indicators.
  final Color accent;

  /// Accent for large filled areas that carry white text (buttons).
  final Color accentFill;

  /// Fills use the plain colour; text uses the `Ink` variant so it stays
  /// readable on light backgrounds.
  final Color correct;
  final Color correctInk;
  final Color wrong;
  final Color wrongInk;
  final Color warning;
  final Color warningInk;
  final Color shadow;

  /// A soft wash of [c] for backgrounds of tinted elements.
  Color tint(Color c, [double strength = 1]) =>
      c.withValues(alpha: (isDark ? 0.20 : 0.12) * strength);

  /// [c] adjusted to read as text/icon on the current surfaces: lightness
  /// is stepped (darker in light mode, lighter in dark mode) until it reaches
  /// a 4.5:1 contrast ratio (WCAG AA for body text) against [surface].
  Color ink(Color c) {
    var hsl = HSLColor.fromColor(c);
    final bgLum = surface.computeLuminance();
    double contrast(Color x) {
      final a = x.computeLuminance(), b = bgLum;
      return (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
    }

    var out = hsl.toColor();
    for (var i = 0; i < 20 && contrast(out) < 4.5; i++) {
      final l = isDark ? hsl.lightness + 0.03 : hsl.lightness - 0.03;
      hsl = hsl.withLightness(l.clamp(0.0, 1.0));
      out = hsl.toColor();
    }
    return out;
  }

  static const light = ArenaTokens(
    isDark: false,
    background: Color(0xFFF4F9FF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE6F0FC),
    border: Color(0xFFD5E4F7),
    text: Color(0xFF0C1E3E),
    textMuted: Color(0xFF4A5C7C),
    accent: Color(0xFF1257C4),
    accentFill: Brand.blue,
    correct: Brand.teal,
    correctInk: Color(0xFF187B63),
    wrong: Brand.coral,
    wrongInk: Color(0xFFBF3D41),
    warning: Brand.amber,
    warningInk: Color(0xFF916309),
    shadow: Color(0x14202442),
  );

  static const dark = ArenaTokens(
    isDark: true,
    background: Color(0xFF08142E),
    surface: Color(0xFF12244A),
    surfaceAlt: Color(0xFF1A2F5C),
    border: Color(0xFF223559),
    text: Color(0xFFF2F7FF),
    textMuted: Color(0xFFA8BBDD),
    accent: Brand.blueBright,
    accentFill: Color(0xFF1756C0),
    correct: Brand.teal,
    correctInk: Color(0xFF5ED3B4),
    wrong: Brand.coral,
    wrongInk: Color(0xFFFF9396),
    warning: Brand.amber,
    warningInk: Color(0xFFF7C866),
    shadow: Color(0x40000000),
  );

  @override
  ArenaTokens copyWith() => this;

  @override
  ArenaTokens lerp(ArenaTokens? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ArenaTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceAlt: l(surfaceAlt, other.surfaceAlt),
      border: l(border, other.border),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      accentFill: l(accentFill, other.accentFill),
      correct: l(correct, other.correct),
      correctInk: l(correctInk, other.correctInk),
      wrong: l(wrong, other.wrong),
      wrongInk: l(wrongInk, other.wrongInk),
      warning: l(warning, other.warning),
      warningInk: l(warningInk, other.warningInk),
      shadow: l(shadow, other.shadow),
    );
  }
}

extension ArenaContext on BuildContext {
  /// Falls back to the default tokens for the current brightness, so
  /// widgets also render under a plain Material theme.
  ArenaTokens get arena {
    final theme = Theme.of(this);
    return theme.extension<ArenaTokens>() ??
        (theme.brightness == Brightness.dark
            ? ArenaTokens.dark
            : ArenaTokens.light);
  }

  TextTheme get type => Theme.of(this).textTheme;
}

const _font = 'Manrope';

TextTheme _textTheme(ArenaTokens t) {
  TextStyle s(
    double size,
    FontWeight w, {
    double height = 1.25,
    double spacing = 0,
    Color? color,
  }) => TextStyle(
    fontFamily: _font,
    fontSize: size,
    fontWeight: w,
    height: height,
    letterSpacing: spacing,
    color: color ?? t.text,
  );
  return TextTheme(
    // Hero numbers (scores, levels).
    displayLarge: s(56, FontWeight.w800, height: 1.05, spacing: -1.5),
    displayMedium: s(44, FontWeight.w800, height: 1.05, spacing: -1.2),
    displaySmall: s(34, FontWeight.w800, height: 1.1, spacing: -0.8),
    // Page titles.
    headlineMedium: s(30, FontWeight.w800, height: 1.15, spacing: -0.6),
    headlineSmall: s(24, FontWeight.w800, height: 1.2, spacing: -0.4),
    // Section headings and card titles.
    titleLarge: s(20, FontWeight.w700, spacing: -0.2),
    titleMedium: s(16, FontWeight.w700),
    titleSmall: s(14, FontWeight.w700),
    bodyLarge: s(16, FontWeight.w500, height: 1.55),
    bodyMedium: s(15, FontWeight.w500, height: 1.45),
    bodySmall: s(13, FontWeight.w500, height: 1.4, color: t.textMuted),
    labelLarge: s(15, FontWeight.w700),
    // Eyebrows / overlines.
    labelMedium: s(12, FontWeight.w800, spacing: 0.9, color: t.textMuted),
    labelSmall: s(11, FontWeight.w700, spacing: 0.4, color: t.textMuted),
  );
}

ThemeData buildArenaTheme(Brightness brightness) {
  final t = brightness == Brightness.dark
      ? ArenaTokens.dark
      : ArenaTokens.light;
  final text = _textTheme(t);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.accentFill,
    onPrimary: Colors.white,
    secondary: Brand.amber,
    onSecondary: const Color(0xFF20243A),
    tertiary: Brand.teal,
    onTertiary: Colors.white,
    error: t.wrongInk,
    onError: Colors.white,
    surface: t.surface,
    onSurface: t.text,
    onSurfaceVariant: t.textMuted,
    surfaceContainerLowest: t.background,
    surfaceContainerLow: t.surface,
    surfaceContainer: t.surface,
    surfaceContainerHigh: t.surfaceAlt,
    surfaceContainerHighest: t.surfaceAlt,
    outline: t.border,
    outlineVariant: t.border,
    shadow: t.shadow,
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.md),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: _font,
    textTheme: text,
    scaffoldBackgroundColor: t.background,
    canvasColor: t.background,
    dividerColor: t.border,
    splashFactory: InkSparkle.splashFactory,
    extensions: [t],
    // Screens slide in along one horizontal axis, so going deeper and
    // coming back read as opposite directions. iOS and macOS are left out
    // so they keep the platform transition and swipe-back gesture.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final p in [
          TargetPlatform.android,
          TargetPlatform.windows,
          TargetPlatform.linux,
          TargetPlatform.fuchsia,
        ])
          p: SharedAxisPageTransitionsBuilder(
            transitionType: SharedAxisTransitionType.horizontal,
            fillColor: t.background,
          ),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.background,
      foregroundColor: t.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleMedium,
    ),
    cardTheme: CardThemeData(
      color: t.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: t.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: t.accentFill,
        foregroundColor: Colors.white,
        disabledBackgroundColor: t.surfaceAlt,
        disabledForegroundColor: t.textMuted,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        shape: buttonShape,
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: t.text,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        side: BorderSide(color: t.border, width: 1.5),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: t.accent,
        minimumSize: const Size(48, 44),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: t.text,
        minimumSize: const Size(44, 44),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.l,
        vertical: 18,
      ),
      labelStyle: text.bodyMedium!.copyWith(color: t.textMuted),
      floatingLabelStyle: text.bodySmall!.copyWith(
        color: t.accent,
        fontWeight: FontWeight.w700,
      ),
      prefixIconColor: t.textMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: t.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: t.border, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: t.accent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: t.wrongInk, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: t.wrongInk, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium!.copyWith(color: t.textMuted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: t.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.isDark ? t.surfaceAlt : t.text,
      contentTextStyle: text.bodyMedium!.copyWith(
        color: t.isDark ? t.text : Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: t.accent,
      linearTrackColor: t.surfaceAlt,
      circularTrackColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      iconColor: t.textMuted,
      textColor: t.text,
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodySmall,
    ),
  );
}
