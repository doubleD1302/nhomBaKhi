import 'package:flutter/material.dart';

class AppTheme {
  static const brand = Color(0xFF4746CE);
  static const banner = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF272579), Color(0xFF5E57E7)],
  );

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? const Color(0xFF101222) : const Color(0xFFF5F6FC);
    final surface = dark ? const Color(0xFF1B1E33) : Colors.white;
    final ink = dark ? const Color(0xFFF4F4FF) : const Color(0xFF181C37);
    final muted = dark ? const Color(0xFFBDC1D7) : const Color(0xFF565F79);
    final line = dark ? const Color(0xFF343853) : const Color(0xFFE1E4F0);
    final primary = dark ? const Color(0xFFBDBAFF) : brand;
    final tint = dark ? const Color(0xFF323161) : const Color(0xFFEBEAFF);
    final scheme =
        ColorScheme.fromSeed(seedColor: brand, brightness: brightness).copyWith(
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      primary: primary,
      onPrimary: dark ? const Color(0xFF202051) : Colors.white,
      primaryContainer: tint,
      onPrimaryContainer: primary,
      secondaryContainer: tint,
      onSecondaryContainer: primary,
      surfaceContainerLow: canvas,
      surfaceContainerHighest: line,
      outlineVariant: line,
      outline: muted,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
    final button =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(15));
    final card =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(21));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: color, width: width),
        );
    const label = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: text.copyWith(
        titleLarge: text.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleMedium: text.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
        bodySmall:
            text.bodySmall?.copyWith(color: muted, fontSize: 13, height: 1.45),
      ),
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        titleSpacing: 6,
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shadowColor: const Color(0x120D1459),
        elevation: 3,
        shape: card.copyWith(side: BorderSide(color: line)),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: card),
      bottomSheetTheme:
          BottomSheetThemeData(backgroundColor: surface, showDragHandle: true),
      popupMenuTheme: PopupMenuThemeData(color: surface, shape: button),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50), shape: button, textStyle: label),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: button,
            side: BorderSide(color: line),
            textStyle: label),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        prefixIconColor: muted,
        suffixIconColor: muted,
        labelStyle: TextStyle(color: muted, fontSize: 15),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: field(line),
        enabledBorder: field(line),
        focusedBorder: field(primary, 1.8),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 1.8),
        errorMaxLines: 3,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary,
        side: WidgetStateBorderSide.resolveWith((states) => BorderSide(
            color: states.contains(WidgetState.selected) ? primary : line)),
        showCheckmark: false,
        shape: const StadiumBorder(),
        labelStyle:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted),
        secondaryLabelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onPrimary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        surfaceTintColor: Colors.transparent,
        backgroundColor: surface,
        indicatorColor: tint,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : muted,
            size: 23)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected) ? primary : muted)),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
          backgroundColor: surface, indicatorColor: tint),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: button,
        backgroundColor: scheme.inverseSurface,
        actionTextColor: scheme.inversePrimary,
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1),
    );
  }
}
