import 'package:material_ui/material_ui.dart';

class _Palette {
  const _Palette({required this.scheme, required this.ground});

  final ColorScheme scheme;

  /// Behind the cards, one step away from the surface they sit on.
  final Color ground;
}

const _light = _Palette(
  ground: Color(0xFFF5F4F0),
  scheme: ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2D3BCB),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFE8EAFB),
    onPrimaryContainer: Color(0xFF2D3BCB),
    secondary: Color(0xFF15171C),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFECEBE6),
    onSecondaryContainer: Color(0xFF4A4F5C),
    tertiary: Color(0xFF8A4B06),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFBEBD0),
    onTertiaryContainer: Color(0xFF8A4B06),
    error: Color(0xFFA4231B),
    onError: Colors.white,
    errorContainer: Color(0xFFFBE4E1),
    onErrorContainer: Color(0xFF7A1912),
    surface: Colors.white,
    onSurface: Color(0xFF15171C),
    onSurfaceVariant: Color(0xFF5B6070),
    outline: Color(0xFFC9CBD3),
    outlineVariant: Color(0xFFE4E2DB),
  ),
);

const _dark = _Palette(
  ground: Color(0xFF101114),
  scheme: ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF9AA5FF),
    onPrimary: Color(0xFF0E1240),
    primaryContainer: Color(0xFF252A66),
    onPrimaryContainer: Color(0xFF9AA5FF),
    secondary: Color(0xFFECEDEF),
    onSecondary: Color(0xFF15171C),
    secondaryContainer: Color(0xFF2A2D35),
    onSecondaryContainer: Color(0xFFC9CCD6),
    tertiary: Color(0xFFF3C98B),
    onTertiary: Color(0xFF3D2A0E),
    tertiaryContainer: Color(0xFF3D2A0E),
    onTertiaryContainer: Color(0xFFF3C98B),
    error: Color(0xFFFF9C93),
    onError: Color(0xFF4A1A16),
    errorContainer: Color(0xFF4A1A16),
    onErrorContainer: Color(0xFFFFB4AB),
    surface: Color(0xFF1A1C21),
    onSurface: Color(0xFFECEDEF),
    onSurfaceVariant: Color(0xFFA6AAB6),
    outline: Color(0xFF6E7281),
    outlineVariant: Color(0xFF2A2D35),
  ),
);

ThemeData buildTheme(Brightness brightness) {
  final palette = brightness == Brightness.dark ? _dark : _light;
  final scheme = palette.scheme;
  final base = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.ground,
  );
  final textTheme = base.textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);

  return base.copyWith(
    textTheme: textTheme.copyWith(
      headlineLarge: textTheme.headlineLarge?.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.ground,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: buttonShape,
        textStyle: buttonText,
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outline, width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const StadiumBorder(),
      extendedTextStyle: buttonText,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surface,
      selectedColor: scheme.secondary,
      showCheckmark: false,
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: _inputBorder(scheme.outline),
      enabledBorder: _inputBorder(scheme.outline),
      focusedBorder: _inputBorder(scheme.primary, width: 2),
      errorBorder: _inputBorder(scheme.error),
      focusedErrorBorder: _inputBorder(scheme.error, width: 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        elevation: const WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
    ),
  );
}

OutlineInputBorder _inputBorder(Color color, {double width = 1.5}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
