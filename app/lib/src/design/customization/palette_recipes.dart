import 'package:flutter/material.dart';

import '../standards/contrast.dart';
import '../tokens/design_palette.dart';
import 'prop.dart';
import 'props/color_props.dart';

/// Draws every colour of the app from the few a theme names.
///
/// [given] are the colours the theme itself names; a recipe reads the ones it
/// starts from there and leaves the rest to be laid over its result.
abstract final class PaletteRecipes {
  static Map<ColorProp, Color> draw(
    PaletteRecipe recipe, {
    required Color accent,
    required Brightness brightness,
    required Map<String, Object?> given,
    double tint = .14,
    double text = 4.5,
    bool muted = false,
  }) => switch (recipe) {
    PaletteRecipe.drawn => _drawn(accent, brightness, text),
    PaletteRecipe.mixed => _mixed(accent, brightness, given, tint, text),
    PaletteRecipe.tonal => _tonal(accent, brightness, muted),
  };

  static const _light = <ColorProp, Color>{
    ColorProps.page: Color(0xFFF3F3F5),
    ColorProps.card: Color(0xFFFFFFFF),
    ColorProps.ink: Color(0xFF171D1C),
    ColorProps.secondary: Color(0xFF4A5553),
    ColorProps.muted: Color(0xFF5B6765),
    ColorProps.tabInk: Color(0xFF3F4947),
    ColorProps.accent: Color(0xFF0D9488),
    ColorProps.accentText: Color(0xFF0B7A70),
    ColorProps.soft: Color(0xFFD5EBE8),
    ColorProps.onSoft: Color(0xFF075E56),
    ColorProps.ask: Color(0xFFE3F0EE),
    ColorProps.divider: Color(0xFFE8EBEB),
    ColorProps.paneLine: Color(0xFFE2E7E6),
    ColorProps.outline: Color(0xFFC5CFCD),
    ColorProps.avatar: Color(0xFFD9E7E5),
    ColorProps.onAvatar: Color(0xFF245F59),
    ColorProps.unread: Color(0xFF0B7A70),
    ColorProps.onUnread: Color(0xFFFFFFFF),
    ColorProps.track: Color(0xFFDFE9E8),
    ColorProps.switchOff: Color(0xFFCDD5D4),
    ColorProps.danger: Color(0xFFB3261E),
    ColorProps.warningSoft: Color(0xFFFDECCF),
    ColorProps.onWarningSoft: Color(0xFF8A5200),
    ColorProps.bubbleIn: Color(0xFFFFFFFF),
    ColorProps.bubbleOut: Color(0xFFCFE9E5),
    ColorProps.grab: Color(0xFFB9C3C1),
    ColorProps.wall: Color(0xFFEEF0F1),
    ColorProps.wallNear: Color(0xFFDCEBE9),
    ColorProps.wallFar: Color(0xFFDFE9EE),
    ColorProps.island: Color(0xECFFFFFF),
    ColorProps.icon: Color(0xFF26302F),
    ColorProps.field: Color(0xFFFFFFFF),
    ColorProps.barrier: Color(0x590B1A18),
    ColorProps.onBubbleIn: Color(0xFF171D1C),
    ColorProps.onBubbleOut: Color(0xFF171D1C),
    ColorProps.success: Color(0xFF43D39E),
    ColorProps.warning: Color(0xFFFFB648),
    ColorProps.secondaryAccent: Color(0xFF6B7280),
  };

  static const _dark = <ColorProp, Color>{
    ColorProps.page: Color(0xFF0D1211),
    ColorProps.card: Color(0xFF1A2120),
    ColorProps.ink: Color(0xFFE6ECEA),
    ColorProps.secondary: Color(0xFFA3B0AD),
    ColorProps.muted: Color(0xFFA3B0AD),
    ColorProps.tabInk: Color(0xFFA3B0AD),
    ColorProps.accent: Color(0xFF0D9488),
    ColorProps.accentText: Color(0xFF5FD0C3),
    ColorProps.soft: Color(0xFF143F3A),
    ColorProps.onSoft: Color(0xFF8FE0D6),
    ColorProps.ask: Color(0xFF12302C),
    ColorProps.divider: Color(0xFF2A3331),
    ColorProps.paneLine: Color(0xFF2A3331),
    ColorProps.outline: Color(0xFF3A4543),
    ColorProps.avatar: Color(0xFF22403C),
    ColorProps.onAvatar: Color(0xFFA5DDD5),
    ColorProps.unread: Color(0xFF5FD0C3),
    ColorProps.onUnread: Color(0xFF04201D),
    ColorProps.track: Color(0xFF2A3331),
    ColorProps.switchOff: Color(0xFF3A4543),
    ColorProps.danger: Color(0xFFFF8A80),
    ColorProps.warningSoft: Color(0xFF3F2E12),
    ColorProps.onWarningSoft: Color(0xFFF5C877),
    ColorProps.bubbleIn: Color(0xFF1F2826),
    ColorProps.bubbleOut: Color(0xFF17463F),
    ColorProps.grab: Color(0xFF3A4543),
    ColorProps.wall: Color(0xFF0C1110),
    ColorProps.wallNear: Color(0xFF12302C),
    ColorProps.wallFar: Color(0x0012302C),
    ColorProps.island: Color(0xF21A2120),
    ColorProps.icon: Color(0xFFDBE4E2),
    ColorProps.field: Color(0xFF1A2120),
    ColorProps.barrier: Color(0x99000000),
    ColorProps.onBubbleIn: Color(0xFFE6ECEA),
    ColorProps.onBubbleOut: Color(0xFFE6ECEA),
    ColorProps.success: Color(0xFF43D39E),
    ColorProps.warning: Color(0xFFFFB648),
    ColorProps.secondaryAccent: Color(0xFF6B7280),
  };

  /// These mean the same in every hue.
  static const _fixed = {
    ColorProps.success,
    ColorProps.warning,
    ColorProps.danger,
    ColorProps.warningSoft,
    ColorProps.onWarningSoft,
    ColorProps.barrier,
    ColorProps.secondaryAccent,
  };

  /// Text of the drawn palette with the ground it has to stay readable on.
  static const _grounds = {
    ColorProps.secondary: ColorProps.card,
    ColorProps.muted: ColorProps.card,
    ColorProps.tabInk: ColorProps.card,
    ColorProps.accentText: ColorProps.card,
    ColorProps.onSoft: ColorProps.soft,
    ColorProps.onAvatar: ColorProps.avatar,
    ColorProps.onUnread: ColorProps.unread,
  };

  /// The quiet tints of the accent. Teal is a strong tint by nature; another hue
  /// turned from it at the same saturation comes out as a grey, so these get
  /// more of their colour.
  static const _tints = {ColorProps.soft, ColorProps.ask, ColorProps.avatar, ColorProps.bubbleOut, ColorProps.wallNear};

  /// The design's own palette, set out for its teal and turned to the hue of
  /// any other accent.
  static Map<ColorProp, Color> _drawn(Color accent, Brightness brightness, double text) {
    final dark = brightness == Brightness.dark;
    final base = dark ? _dark : _light;
    final teal = DesignPalette.drawnAccent;
    if (accent.toARGB32() == teal.toARGB32()) return base;
    final from = HSLColor.fromColor(teal), to = HSLColor.fromColor(accent);
    // A greyer accent makes a greyer page, never a more colourful one.
    final keep = (to.saturation / from.saturation).clamp(0.0, 1.0);
    Color turn(ColorProp role, Color c) {
      final hsl = HSLColor.fromColor(c);
      final more = _tints.contains(role) && !dark ? 1.8 : 1.0;
      return hsl
          .withHue((hsl.hue + to.hue - from.hue) % 360)
          .withSaturation((hsl.saturation * keep * more).clamp(0, 1))
          .toColor();
    }

    final out = {
      for (final MapEntry(key: role, value: c) in base.entries)
        role: _fixed.contains(role) || (role == ColorProps.page && !dark) ? c : turn(role, c),
    };
    out[ColorProps.accent] = accent;
    for (final MapEntry(key: ink, value: ground) in _grounds.entries) {
      out[ink] = readableOn(out[ground]!, out[ink]!, text);
    }
    return out;
  }

  /// From the page, the card, the ink and the accent: everything between them
  /// is one laid thinly over another.
  static Map<ColorProp, Color> _mixed(
    Color accent,
    Brightness brightness,
    Map<String, Object?> given,
    double tint,
    double text,
  ) {
    final dark = brightness == Brightness.dark;
    final base = dark ? _dark : _light;
    Color start(ColorProp role, Color other) => switch (given[role.path]) {
      final Color c => c,
      _ => other,
    };
    final page = start(ColorProps.page, dark ? const Color(0xFF111113) : const Color(0xFFF4F4F5));
    final card = start(ColorProps.card, dark ? const Color(0xFF1C1C1F) : const Color(0xFFFFFFFF));
    final ink = start(ColorProps.ink, dark ? const Color(0xFFECECEE) : const Color(0xFF18181B));
    Color over(Color top, double a, Color ground) => Color.alphaBlend(top.withValues(alpha: a), ground);
    final soft = start(ColorProps.soft, over(accent, tint * (dark ? 1.5 : 1), card));
    final accentText = readableOn(card, accent, text);
    final onSoft = readableOn(soft, dark ? accent : over(accent, .75, ink), text);
    final danger = start(ColorProps.danger, base[ColorProps.danger]!);
    final warning = start(ColorProps.warning, base[ColorProps.warning]!);
    final warningSoft = over(warning, .18, card);
    return {
      ColorProps.page: page,
      ColorProps.card: card,
      ColorProps.field: card,
      ColorProps.island: card.withValues(alpha: .93),
      ColorProps.barrier: base[ColorProps.barrier]!,
      ColorProps.ink: ink,
      ColorProps.secondary: readableOn(card, over(ink, .72, card), text),
      ColorProps.muted: readableOn(card, over(ink, .62, card), text),
      ColorProps.tabInk: readableOn(card, over(ink, .72, card), text),
      ColorProps.accent: accent,
      ColorProps.accentText: accentText,
      ColorProps.icon: over(ink, .9, card),
      ColorProps.soft: soft,
      ColorProps.onSoft: onSoft,
      ColorProps.ask: over(accent, tint * .6, card),
      ColorProps.divider: over(ink, .1, card),
      ColorProps.paneLine: over(ink, .1, page),
      ColorProps.outline: over(ink, .24, card),
      ColorProps.avatar: soft,
      ColorProps.onAvatar: onSoft,
      ColorProps.unread: accentText,
      ColorProps.onUnread: readableOn(accentText, dark ? page : Colors.white, text),
      ColorProps.track: over(ink, .1, card),
      ColorProps.switchOff: over(ink, .22, card),
      ColorProps.success: base[ColorProps.success]!,
      ColorProps.warning: warning,
      ColorProps.danger: readableOn(card, danger, text),
      ColorProps.secondaryAccent: base[ColorProps.secondaryAccent]!,
      ColorProps.warningSoft: warningSoft,
      ColorProps.onWarningSoft: readableOn(warningSoft, warning, text),
      ColorProps.bubbleIn: card,
      ColorProps.bubbleOut: soft,
      ColorProps.onBubbleIn: ink,
      ColorProps.onBubbleOut: readableOn(soft, ink, text),
      ColorProps.grab: over(ink, .28, page),
      ColorProps.wall: page,
      ColorProps.wallNear: over(accent, tint * .6, page),
      ColorProps.wallFar: over(accent, tint * .3, page),
    };
  }

  /// Tones of one colour, as Material 3 makes them. [muted] keeps only its
  /// hue: the shades read as warm or cool greys.
  static Map<ColorProp, Color> _tonal(Color accent, Brightness brightness, bool muted) {
    final dark = brightness == Brightness.dark;
    final base = dark ? _dark : _light;
    final s = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      dynamicSchemeVariant: muted ? DynamicSchemeVariant.neutral : DynamicSchemeVariant.tonalSpot,
    );
    // The neutral scheme's accents still carry a tint; this takes a further
    // share of it. The lightness stays, and with it every contrast.
    Color shade(Color c) {
      if (!muted) return c;
      final hsl = HSLColor.fromColor(c);
      return hsl.withSaturation(hsl.saturation * .6).toColor();
    }

    final primary = shade(s.primary), soft = shade(s.secondaryContainer);
    final onSoft = shade(s.onSecondaryContainer);
    final card = dark ? s.surfaceContainerHigh : s.surfaceContainerLowest;
    final page = dark ? s.surface : s.surfaceContainer;
    return {
      ColorProps.page: page,
      ColorProps.card: card,
      ColorProps.field: card,
      ColorProps.island: card.withValues(alpha: .94),
      ColorProps.barrier: base[ColorProps.barrier]!,
      ColorProps.ink: s.onSurface,
      ColorProps.secondary: s.onSurfaceVariant,
      ColorProps.muted: s.onSurfaceVariant,
      ColorProps.tabInk: s.onSurfaceVariant,
      ColorProps.accent: primary,
      ColorProps.accentText: primary,
      ColorProps.icon: s.onSurface,
      ColorProps.soft: soft,
      ColorProps.onSoft: onSoft,
      ColorProps.ask: Color.lerp(soft, card, .5)!,
      ColorProps.divider: s.outlineVariant.withValues(alpha: .55),
      ColorProps.paneLine: s.outlineVariant,
      ColorProps.outline: s.outlineVariant,
      ColorProps.avatar: soft,
      ColorProps.onAvatar: onSoft,
      ColorProps.unread: primary,
      ColorProps.onUnread: shade(s.onPrimary),
      ColorProps.track: s.surfaceContainerHighest,
      ColorProps.switchOff: s.outlineVariant,
      ColorProps.success: base[ColorProps.success]!,
      ColorProps.warning: base[ColorProps.warning]!,
      ColorProps.danger: base[ColorProps.danger]!,
      ColorProps.secondaryAccent: s.secondary,
      ColorProps.warningSoft: base[ColorProps.warningSoft]!,
      ColorProps.onWarningSoft: base[ColorProps.onWarningSoft]!,
      ColorProps.bubbleIn: card,
      // The container of a strong accent is too loud for a page of messages.
      ColorProps.bubbleOut: muted ? shade(s.primaryContainer) : soft,
      ColorProps.onBubbleIn: s.onSurface,
      ColorProps.onBubbleOut: muted ? shade(s.onPrimaryContainer) : onSoft,
      ColorProps.grab: s.outlineVariant,
      ColorProps.wall: page,
      ColorProps.wallNear: Color.lerp(soft, page, .6)!,
      ColorProps.wallFar: page.withValues(alpha: 0),
    };
  }
}
