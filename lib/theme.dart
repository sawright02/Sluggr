import 'package:material_ui/material_ui.dart';

const _font = 'Figtree';

// From the app icon.
const _navy = Color(0xFF213242);
const _gold = Color(0xFFD5A64E);
const _sky = Color(0xFF82E0F9);

/// The app's look, in the icon's colors: sky blue for lines and links, gold
/// for main buttons, and navy for text or, in the dark, for surfaces.
ThemeData sluggrTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(seedColor: _navy, brightness: brightness)
      .copyWith(
        // On white, the icon's blue is too pale to read, so it's deepened.
        primary: dark ? _sky : const Color(0xFF12688A),
        onPrimary: dark ? _navy : Colors.white,
        surface: dark ? const Color(0xFF15212C) : Colors.white,
        onSurface: dark ? const Color(0xFFEEF3F7) : _navy,
        onSurfaceVariant: dark
            ? const Color(0xFFA9B8C5)
            : const Color(0xFF566675),
        surfaceContainerLow: dark ? _navy : Colors.white,
        surfaceContainer: dark ? _navy : const Color(0xFFF5F8FA),
        surfaceContainerHigh: dark
            ? const Color(0xFF283B4C)
            : const Color(0xFFEDF2F5),
        surfaceContainerHighest: dark
            ? const Color(0xFF283B4C)
            : const Color(0xFFEDF2F5),
        outlineVariant: dark
            ? const Color(0xFF34495C)
            : const Color(0xFFDDE5EA),
        surfaceTint: Colors.transparent,
      );
  final base = ThemeData(colorScheme: colors, fontFamily: _font).textTheme;
  TextStyle? bold(TextStyle? style, double size, {double spacing = 0}) =>
      style?.copyWith(
        fontSize: size,
        height: 1.15,
        fontWeight: FontWeight.w800,
        letterSpacing: spacing,
      );
  final text = base.copyWith(
    displayMedium: bold(base.displayMedium, 52, spacing: -1.5),
    displaySmall: bold(base.displaySmall, 38, spacing: -0.8),
    headlineLarge: bold(base.headlineLarge, 34, spacing: -0.7),
    headlineMedium: bold(base.headlineMedium, 28, spacing: -0.5),
    titleLarge: bold(base.titleLarge, 20),
    titleMedium: base.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    bodyLarge: base.bodyLarge?.copyWith(letterSpacing: 0),
    bodyMedium: base.bodyMedium?.copyWith(letterSpacing: 0),
    bodySmall: base.bodySmall?.copyWith(
      fontSize: 13,
      letterSpacing: 0,
      color: colors.onSurfaceVariant,
    ),
  );
  const buttonSize = Size(64, 52);
  final buttonText = text.labelLarge?.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
  return ThemeData(
    colorScheme: colors,
    fontFamily: _font,
    scaffoldBackgroundColor: colors.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: colors.onSurface),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: _gold,
        foregroundColor: _navy,
        minimumSize: buttonSize,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        textStyle: buttonText,
        side: BorderSide(color: colors.outlineVariant, width: 1.5),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: _gold,
      foregroundColor: _navy,
      elevation: 2,
      shape: const StadiumBorder(),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: _inputBorder(BorderSide.none),
      enabledBorder: _inputBorder(BorderSide.none),
      focusedBorder: _inputBorder(BorderSide(color: colors.primary, width: 2)),
      errorBorder: _inputBorder(BorderSide(color: colors.error)),
      focusedErrorBorder: _inputBorder(
        BorderSide(color: colors.error, width: 2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

OutlineInputBorder _inputBorder(BorderSide side) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(16),
  borderSide: side,
);

/// Makes a text box stand out in a dialog, which is otherwise its color.
InputDecoration dialogField(BuildContext context, InputDecoration decoration) {
  final colors = Theme.of(context).colorScheme;
  return decoration.copyWith(
    fillColor: colors.surface,
    enabledBorder: _inputBorder(BorderSide(color: colors.outline)),
  );
}

const _lightTints = [
  Color(0xFFDFEADF),
  Color(0xFFF6E8C4),
  Color(0xFFDCE7F2),
  Color(0xFFF4DFD8),
  Color(0xFFCFE5E6),
];
const _darkTints = [
  Color(0xFF24423C),
  Color(0xFF45412F),
  Color(0xFF29435F),
  Color(0xFF40374F),
  Color(0xFF1D4752),
];

/// The color behind a card's photo. Always the same one for a given card.
Color cardTint(BuildContext context, String cardId) {
  final tints = Theme.of(context).brightness == Brightness.dark
      ? _darkTints
      : _lightTints;
  return tints[cardId.codeUnits.fold(0, (sum, unit) => sum + unit) %
      tints.length];
}
