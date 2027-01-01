import 'package:flutter/material.dart';

class AppTheme {
  static const brand = Color(0xFF1E49E2);
  static const navy = Color(0xFF0D1F4F);
  static const royal = Color(0xFF2A5AF0);
  static const sun = Color(0xFFFFC13B);
  static const emerald = Color(0xFF066B54);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? const Color(0xFF0B1220) : const Color(0xFFF2F5FB);
    final surface = dark ? const Color(0xFF142034) : Colors.white;
    final tray = dark ? const Color(0xFF1B2A44) : const Color(0xFFE6ECF7);
    final ink = dark ? const Color(0xFFF2F6FF) : const Color(0xFF0F1B33);
    final muted = dark ? const Color(0xFFA9BBD6) : const Color(0xFF566782);
    final line = dark ? const Color(0xFF253654) : const Color(0xFFDFE7F3);
    final primary = dark ? const Color(0xFF8FB5FF) : brand;
    final tint = dark ? const Color(0xFF1C3463) : const Color(0xFFE6EEFF);
    final scheme =
        ColorScheme.fromSeed(seedColor: brand, brightness: brightness).copyWith(
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      primary: primary,
      onPrimary: dark ? const Color(0xFF07214A) : Colors.white,
      primaryContainer: tint,
      onPrimaryContainer: primary,
      secondaryContainer: tint,
      onSecondaryContainer: primary,
      surfaceContainerLow: canvas,
      surfaceContainerHigh: tray,
      surfaceContainerHighest: line,
      outlineVariant: line,
      outline: muted,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
    final button =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final card =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: color, width: width),
        );
    const label = TextStyle(
        fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: 0);
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: text.copyWith(
        titleLarge: text.titleLarge?.copyWith(
            fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.5),
        titleMedium: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 15.5,
            height: 1.3,
            letterSpacing: -0.25),
        // Chữ Việt có dấu đọc gọn hơn khi bỏ khoảng cách chữ của Material.
        bodyLarge: text.bodyLarge?.copyWith(letterSpacing: 0),
        bodyMedium: text.bodyMedium?.copyWith(letterSpacing: 0),
        labelLarge: text.labelLarge?.copyWith(letterSpacing: 0),
        bodySmall: text.bodySmall?.copyWith(
            color: muted, fontSize: 13, height: 1.4, letterSpacing: 0),
      ),
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        titleSpacing: 8,
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
            color: ink,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.45),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: dark ? card : card.copyWith(side: BorderSide(color: line)),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: card),
      textButtonTheme: TextButtonThemeData(
          style:
              TextButton.styleFrom(textStyle: label.copyWith(fontSize: 13.5))),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(color: surface, shape: button),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            elevation: 0,
            minimumSize: const Size(0, 44),
            shape: button,
            textStyle: label),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            shape: button,
            side: BorderSide(color: line),
            textStyle: label),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: dark ? const Color(0xFF101A2C) : const Color(0xFFF8FAFE),
        prefixIconColor: muted,
        suffixIconColor: muted,
        labelStyle: TextStyle(color: muted, fontSize: 14.5),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted),
        secondaryLabelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onPrimary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        surfaceTintColor: Colors.transparent,
        backgroundColor: surface,
        indicatorColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : muted,
            size: 24)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11,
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
