import 'package:flutter/material.dart';
import 'color_utils.dart';

/// App sections. Pomodoro intentionally stays strictly black, white and grey.
enum AppSection { todo, tracker, notes, pomodoro, progress }

extension AppSectionExt on AppSection {
  String get label {
    switch (this) {
      case AppSection.todo:
        return 'To-Do';
      case AppSection.tracker:
        return 'Tracker';
      case AppSection.notes:
        return 'Notes';
      case AppSection.pomodoro:
        return 'Pomodoro';
      case AppSection.progress:
        return 'Progress';
    }
  }
}

/// Core Grove brand palette and adaptive theme builder.
class GroveTheme {
  GroveTheme._();

  // Core brand identity colours.
  static const Color brandGreen = Color(0xFF1F3D2B);
  static const Color brandBeige = Color(0xFFEADFC8);
  static const Color brandGreenSoft = Color(0xFF3A6B4C);
  static const Color brandSage = Color(0xFF7CA982);

  // Dark surfaces (default theme).
  static const Color darkBg = Color(0xFF0A0C0B);
  static const Color darkSurface = Color(0xFF131715);
  static const Color darkSurfaceRaised = Color(0xFF1B201D);
  static const Color darkBorder = Color(0xFF262D29);
  static const Color darkText = Color(0xFFF3EFE6);
  static const Color darkMuted = Color(0xFF9EA6A0);

  // Light surfaces.
  static const Color lightBg = Color(0xFFF7F4EC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFEEE8DA);
  static const Color lightBorder = Color(0xFFD8D0BF);
  static const Color lightText = Color(0xFF161C18);
  static const Color lightMuted = Color(0xFF5D6660);

  // Shared status mark colours.
  static const Color statusDone = Color(0xFF32C26B);
  static const Color statusNotDone = Color(0xFFE5484D);
  static const Color statusSkipped = Color(0xFFF5B72E);
  static const Color statusPostponed = Color(0xFF3B82F6);

  // Default section accents (customisable from colour wheel except Pomodoro).
  static const Color defaultTodoColor = Color(0xFF4F8A68);
  static const Color defaultTrackerColor = Color(0xFFD4B483);
  static const Color defaultNotesColor = Color(0xFF6B9AC4);
  static const Color defaultProgressColor = Color(0xFF7CA982);

  // Strictly monochrome Pomodoro palette.
  static const Color pomoBlack = Color(0xFF000000);
  static const Color pomoCardDark = Color(0xFF121212);
  static const Color pomoCardLight = Color(0xFF1E1E1E);
  static const Color pomoDigit = Color(0xFFD9D9D9);
  static const Color pomoWhite = Color(0xFFF5F5F5);
  static const Color pomoGrey = Color(0xFF8A8A8A);
  static const Color pomoBorder = Color(0xFF2A2A2A);

  static ThemeData buildTheme({
    required bool isDark,
    Color seedAccent = brandGreenSoft,
  }) {
    final bg = isDark ? darkBg : lightBg;
    final surface = isDark ? darkSurface : lightSurface;
    final raised = isDark ? darkSurfaceRaised : lightSurfaceRaised;
    final border = isDark ? darkBorder : lightBorder;
    final text = isDark ? darkText : lightText;
    final muted = isDark ? darkMuted : lightMuted;

    final visibleAccent = ColorUtils.ensureVisibleAccent(
      seedAccent,
      surface,
      minContrast: 3.0,
    );
    final onAccent = ColorUtils.readableOn(visibleAccent);

    final colorScheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: visibleAccent,
      onPrimary: onAccent,
      secondary: isDark ? brandBeige : brandGreen,
      onSecondary: isDark ? darkText : lightText,
      error: statusNotDone,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: raised,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.6),
    ).copyWith(
      onSecondary: isDark ? const Color(0xFF141815) : const Color(0xFFF6F2E9),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      dividerColor: border,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          color: text,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border.withValues(alpha: 0.7), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: raised,
        hintStyle: TextStyle(color: muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: visibleAccent, width: 1.5),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: visibleAccent,
        foregroundColor: onAccent,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: visibleAccent.withValues(alpha: isDark ? 0.24 : 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? visibleAccent : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? visibleAccent : muted,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: visibleAccent.withValues(alpha: isDark ? 0.24 : 0.18),
        selectedIconTheme: IconThemeData(color: visibleAccent, size: 22),
        unselectedIconTheme: IconThemeData(color: muted, size: 22),
        selectedLabelTextStyle: TextStyle(
          color: visibleAccent,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: muted,
          fontWeight: FontWeight.w500,
          fontSize: 12.5,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? raised : darkSurface,
        contentTextStyle: const TextStyle(color: darkText),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: text,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: text,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(color: text, fontSize: 15, height: 1.4),
        bodyMedium: TextStyle(color: text, fontSize: 14, height: 1.4),
        bodySmall: TextStyle(color: muted, fontSize: 12, height: 1.35),
      ),
    );
  }
}
