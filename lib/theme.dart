import 'package:material_ui/material_ui.dart';

const _font = 'Figtree';

/// The app's look: plain surfaces that leave the color to the cards.
ThemeData sluggrTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF1F3FD6),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFFAEBBFF) : const Color(0xFF1F3FD6),
        onPrimary: dark ? const Color(0xFF0B1A66) : Colors.white,
        surface: dark ? const Color(0xFF111318) : Colors.white,
        onSurface: dark ? const Color(0xFFF1F2F6) : const Color(0xFF14161C),
        onSurfaceVariant: dark
            ? const Color(0xFFAAB0BE)
            : const Color(0xFF5B6070),
        surfaceContainerLow: dark ? const Color(0xFF191C22) : Colors.white,
        surfaceContainer: dark
            ? const Color(0xFF191C22)
            : const Color(0xFFF7F8FA),
        surfaceContainerHigh: dark
            ? const Color(0xFF22262E)
            : const Color(0xFFF0F1F5),
        surfaceContainerHighest: dark
            ? const Color(0xFF22262E)
            : const Color(0xFFF0F1F5),
        outlineVariant: dark
            ? const Color(0xFF2E333D)
            : const Color(0xFFE4E6EC),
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
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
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

const _lightTints = [
  Color(0xFFDFEADF),
  Color(0xFFF6E8C4),
  Color(0xFFDCE7F2),
  Color(0xFFF4DFD8),
  Color(0xFFCFE5E6),
];
const _darkTints = [
  Color(0xFF26362A),
  Color(0xFF3A3220),
  Color(0xFF223042),
  Color(0xFF3B2A27),
  Color(0xFF1E3638),
];

/// The color behind a card's photo. Always the same one for a given card.
Color cardTint(BuildContext context, String cardId) {
  final tints = Theme.of(context).brightness == Brightness.dark
      ? _darkTints
      : _lightTints;
  return tints[cardId.codeUnits.fold(0, (sum, unit) => sum + unit) %
      tints.length];
}
