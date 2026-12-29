import 'package:material_ui/material_ui.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryLight = Color(0xFF0A8467);
  static const Color primaryDark = Color(0xFF2DD4A7);
  static const Color profit = Color(0xFF16A34A);
  static const Color loss = Color(0xFFE5484D);
  static const Color gold = Color(0xFFF59E0B);
  static const Color brandDark = Color(0xFF0B1B2E);
  static const Color brandTeal = Color(0xFF0A5C5A);

  static const _bgLight = Color(0xFFF4F6F9);
  static const _cardLight = Color(0xFFFFFFFF);
  static const _lineLight = Color(0xFFE2E8F0);
  static const _bgDark = Color(0xFF0A0F1C);
  static const _cardDark = Color(0xFF111827);
  static const _lineDark = Color(0xFF1F2A3D);

  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;
  static Color page(BuildContext c) => _dark(c) ? _bgDark : _bgLight;
  static Color card(BuildContext c) => _dark(c) ? _cardDark : _cardLight;
  static Color line(BuildContext c) => _dark(c) ? _lineDark : _lineLight;

  /// Digits of equal width, so columns of money line up.
  static TextStyle numeric(TextStyle? s) => (s ?? const TextStyle()).copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final primary = dark ? primaryDark : primaryLight;
    final onPrimary = dark ? const Color(0xFF04261D) : Colors.white;
    final bg = dark ? _bgDark : _bgLight;
    final card = dark ? _cardDark : _cardLight;
    final line = dark ? _lineDark : _lineLight;
    final field = dark ? const Color(0xFF0E1523) : Colors.white;
    final text = dark ? const Color(0xFFE6EBF3) : const Color(0xFF0F172A);
    final muted = dark ? const Color(0xFF93A1B5) : const Color(0xFF5B6B80);
    final tint = Color.alphaBlend(
      primary.withValues(alpha: dark ? 0.18 : 0.12),
      card,
    );

    final scheme = ColorScheme.fromSeed(seedColor: primaryLight, brightness: b)
        .copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: tint,
          onPrimaryContainer: text,
          secondaryContainer: tint,
          onSecondaryContainer: primary,
          surface: bg,
          onSurface: text,
          onSurfaceVariant: muted,
          outline: dark ? const Color(0xFF3A4A63) : const Color(0xFFC5CEDA),
          outlineVariant: line,
          error: loss,
        );

    final base = ThemeData(
      brightness: b,
      useMaterial3: true,
    ).textTheme.apply(bodyColor: text, displayColor: text);
    final textTheme = base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.4),
    );

    OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: bg,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: line),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: text,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: ob(line),
        enabledBorder: ob(line),
        focusedBorder: ob(primary, 2),
        errorBorder: ob(loss),
        focusedErrorBorder: ob(loss, 2),
        labelStyle: TextStyle(color: muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: control,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: control,
          side: BorderSide(color: line),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: text),
        selectedColor: tint,
        checkmarkColor: primary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        height: 68,
        indicatorColor: tint,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark
            ? const Color(0xFF1F2A3D)
            : const Color(0xFF0F172A),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
