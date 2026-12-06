import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF15171C);
const _muted = Color(0xFF5B6070);
const _ground = Color(0xFFF5F4F0);
const _line = Color(0xFFE4E2DB);
const _primary = Color(0xFF2D3BCB);

const _scheme = ColorScheme(
  brightness: Brightness.light,
  primary: _primary,
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFE8EAFB),
  onPrimaryContainer: _primary,
  secondary: _ink,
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
  onSurface: _ink,
  onSurfaceVariant: _muted,
  outline: Color(0xFFD5D3CB),
  outlineVariant: _line,
);

ThemeData buildTheme() {
  final base = ThemeData(
    colorScheme: _scheme,
    scaffoldBackgroundColor: _ground,
  );
  final textTheme = base.textTheme.apply(bodyColor: _ink, displayColor: _ink);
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
    appBarTheme: const AppBarTheme(
      backgroundColor: _ground,
      foregroundColor: _ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: _ink,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: _line),
      ),
    ),
    dividerTheme: const DividerThemeData(color: _line, space: 1, thickness: 1),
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
        foregroundColor: _ink,
        side: const BorderSide(color: Color(0xFFC9CBD3), width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      shape: StadiumBorder(),
      extendedTextStyle: buttonText,
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: _ink,
      showCheckmark: false,
      shape: StadiumBorder(side: BorderSide(color: _line)),
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 10),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: _inputBorder(_scheme.outline),
      enabledBorder: _inputBorder(_scheme.outline),
      focusedBorder: _inputBorder(_primary, width: 2),
      errorBorder: _inputBorder(_scheme.error),
      focusedErrorBorder: _inputBorder(_scheme.error, width: 2),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        elevation: const WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _line),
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
