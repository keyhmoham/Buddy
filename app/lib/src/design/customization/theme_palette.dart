import 'package:flutter/material.dart';

import 'color_codec.dart';
import '../tokens/design_palette.dart';

/// One selectable color story proposed by a theme pack (settings swatches).
@immutable
class ThemePaletteOption {
  const ThemePaletteOption({
    required this.id,
    required this.label,
    required this.accent,
    this.secondary,
    this.success,
    this.warning,
    this.danger,
    this.accentDark,
    this.muted = false,
  });

  final String id;
  final String label;
  final Color accent;

  /// Greyed accent. Packs that build their roles from the accent's hue (Paper)
  /// use the low-chroma neutral scheme and strip a further share of the
  /// accent's saturation, so primary and container shades read as warm greys
  /// instead of a coloured tint. Only the hue of [accent] matters then.
  final bool muted;

  /// Accent for dark mode when the light one is too deep to read on a dark
  /// surface. Null keeps [accent] in both modes.
  final Color? accentDark;
  final Color? secondary;
  final Color? success;
  final Color? warning;
  final Color? danger;

  /// This option as it applies under [brightness]: dark mode swaps in
  /// [accentDark] when the option has one.
  ThemePaletteOption forBrightness(Brightness brightness) =>
      brightness == Brightness.dark && accentDark != null
          ? ThemePaletteOption(
              id: id,
              label: label,
              accent: accentDark!,
              secondary: secondary,
              success: success,
              warning: warning,
              danger: danger,
              muted: muted,
            )
          : this;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'accent': colorToHex(accent),
        if (accentDark != null) 'accent_dark': colorToHex(accentDark!),
        if (secondary != null) 'secondary': colorToHex(secondary!),
        if (success != null) 'success': colorToHex(success!),
        if (warning != null) 'warning': colorToHex(warning!),
        if (danger != null) 'danger': colorToHex(danger!),
        if (muted) 'muted': true,
      };

  factory ThemePaletteOption.fromJson(Map<String, dynamic> json) =>
      ThemePaletteOption(
        id: '${json['id'] ?? ''}',
        label: '${json['label'] ?? json['id'] ?? 'Accent'}',
        accent: parseColor(json['accent']) ?? DesignPalette.standardAccent,
        accentDark: parseColor(json['accent_dark']),
        secondary: parseColor(json['secondary'] ?? json['secondary_accent']),
        success: parseColor(json['success']),
        warning: parseColor(json['warning']),
        danger: parseColor(json['danger']),
        muted: json['muted'] == true,
      );
}
