import 'package:flutter/material.dart';

/// Utilities for keeping text and controls readable on any user-chosen colour.
class ColorUtils {
  ColorUtils._();

  /// Returns the WCAG 2.1 contrast ratio between [a] and [b] (1.0 .. 21.0).
  static double contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Picks pure dark charcoal or crisp off-white — whichever has higher contrast
  /// against [background]. Never returns low-contrast mid-grey.
  static Color readableOn(
    Color background, {
    Color darkText = const Color(0xFF111613),
    Color lightText = const Color(0xFFF6F2E9),
  }) {
    final darkRatio = contrastRatio(background, darkText);
    final lightRatio = contrastRatio(background, lightText);
    return darkRatio >= lightRatio ? darkText : lightText;
  }

  /// Secondary muted text colour that still stays legible on [background].
  static Color mutedOn(Color background) {
    final fg = readableOn(background);
    return fg.withValues(alpha: 0.72);
  }

  /// Ensures an accent colour stands out against [surface] by adjusting lightness
  /// if contrast is too low (e.g. dark navy picked on a dark background).
  static Color ensureVisibleAccent(
    Color accent,
    Color surface, {
    double minContrast = 3.0,
  }) {
    if (contrastRatio(accent, surface) >= minContrast) {
      return accent;
    }
    final hsl = HSLColor.fromColor(accent);
    final isDarkSurface = surface.computeLuminance() < 0.5;
    double lightness = hsl.lightness;
    for (int i = 0; i < 16; i++) {
      lightness = isDarkSurface
          ? (lightness + 0.05).clamp(0.0, 0.92)
          : (lightness - 0.05).clamp(0.08, 1.0);
      final candidate = hsl.withLightness(lightness).toColor();
      if (contrastRatio(candidate, surface) >= minContrast) {
        return candidate;
      }
    }
    return isDarkSurface ? const Color(0xFFEADFC8) : const Color(0xFF1F3D2B);
  }

  /// Subtle tinted pill/container background for icons or tags.
  static Color softTint(Color accent, {required bool isDark}) {
    return isDark
        ? accent.withValues(alpha: 0.20)
        : accent.withValues(alpha: 0.14);
  }

  /// Converts a colour to `#RRGGBB`.
  static String toHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
