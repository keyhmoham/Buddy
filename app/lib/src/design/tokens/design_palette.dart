import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'buddy_tokens.dart';
import '../customization/default_theme_packs.dart';
import 'theme_surface.dart';

/// The colours the app's pages are drawn with.
///
/// Sky's are the design's own, set out for its teal accent and turned to the
/// hue of any other accent. Every other pack fills the same roles from its own
/// scheme, so a page asks for a role and never for a colour.
@immutable
class DesignPalette {
  const DesignPalette({
    required this.page,
    required this.card,
    required this.ink,
    required this.secondary,
    required this.muted,
    required this.tabInk,
    required this.accent,
    required this.accentText,
    required this.soft,
    required this.onSoft,
    required this.ask,
    required this.divider,
    required this.paneLine,
    required this.outline,
    required this.avatar,
    required this.onAvatar,
    required this.unread,
    required this.onUnread,
    required this.track,
    required this.switchOff,
    required this.danger,
    required this.warningSoft,
    required this.onWarningSoft,
    required this.bubbleIn,
    required this.bubbleOut,
    required this.grab,
    required this.wall,
    required this.wallNear,
    required this.wallFar,
    required this.island,
    required this.icon,
  });

  final Color page, card;

  /// Text: what is read first, the second line, and icons, times and hints.
  final Color ink, secondary, muted;
  final Color tabInk;

  /// Fills with nothing written on them: rings, switches, dots.
  final Color accent;

  /// The accent as text, dark enough to read on a card and on the page.
  final Color accentText;

  /// The quiet accent behind a chosen tab, a row's button and an icon.
  final Color soft, onSoft;
  final Color ask;

  /// Between two rows, and around a chip.
  final Color divider, outline;

  /// Between two panes of a wide window, and beside its rail.
  final Color paneLine;
  final Color avatar, onAvatar;
  final Color unread, onUnread;

  /// The part of a ring that is not done yet.
  final Color track;

  /// A switch that is off, behind its white knob.
  final Color switchOff;
  final Color danger;
  final Color warningSoft, onWarningSoft;

  /// A chat's messages: theirs and yours.
  final Color bubbleIn, bubbleOut;

  /// The handle of a sheet.
  final Color grab;

  /// Behind a chat, with a glow near its top end and one near its bottom
  /// start.
  final Color wall, wallNear, wallFar;

  /// What floats over that wall: the header's parts and the composer.
  final Color island;

  /// An icon that is a button.
  final Color icon;

  static const _teal = Color(0xFF0D9488);

  static const _light = DesignPalette(
    page: Color(0xFFF3F3F5),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF171D1C),
    secondary: Color(0xFF4A5553),
    muted: Color(0xFF5B6765),
    tabInk: Color(0xFF3F4947),
    accent: _teal,
    accentText: Color(0xFF0B7A70),
    soft: Color(0xFFD5EBE8),
    onSoft: Color(0xFF075E56),
    ask: Color(0xFFE3F0EE),
    divider: Color(0xFFE8EBEB),
    paneLine: Color(0xFFE2E7E6),
    outline: Color(0xFFC5CFCD),
    avatar: Color(0xFFD9E7E5),
    onAvatar: Color(0xFF245F59),
    unread: Color(0xFF0B7A70),
    onUnread: Color(0xFFFFFFFF),
    track: Color(0xFFDFE9E8),
    switchOff: Color(0xFFCDD5D4),
    danger: Color(0xFFB3261E),
    warningSoft: Color(0xFFFDECCF),
    onWarningSoft: Color(0xFF8A5200),
    bubbleIn: Color(0xFFFFFFFF),
    bubbleOut: Color(0xFFCFE9E5),
    grab: Color(0xFFB9C3C1),
    wall: Color(0xFFEEF0F1),
    wallNear: Color(0xFFDCEBE9),
    wallFar: Color(0xFFDFE9EE),
    island: Color(0xECFFFFFF),
    icon: Color(0xFF26302F),
  );

  static const _dark = DesignPalette(
    page: Color(0xFF0D1211),
    card: Color(0xFF1A2120),
    ink: Color(0xFFE6ECEA),
    secondary: Color(0xFFA3B0AD),
    muted: Color(0xFFA3B0AD),
    tabInk: Color(0xFFA3B0AD),
    accent: _teal,
    accentText: Color(0xFF5FD0C3),
    soft: Color(0xFF143F3A),
    onSoft: Color(0xFF8FE0D6),
    ask: Color(0xFF12302C),
    divider: Color(0xFF2A3331),
    paneLine: Color(0xFF2A3331),
    outline: Color(0xFF3A4543),
    avatar: Color(0xFF22403C),
    onAvatar: Color(0xFFA5DDD5),
    unread: Color(0xFF5FD0C3),
    onUnread: Color(0xFF04201D),
    track: Color(0xFF2A3331),
    switchOff: Color(0xFF3A4543),
    danger: Color(0xFFFF8A80),
    warningSoft: Color(0xFF3F2E12),
    onWarningSoft: Color(0xFFF5C877),
    bubbleIn: Color(0xFF1F2826),
    bubbleOut: Color(0xFF17463F),
    grab: Color(0xFF3A4543),
    wall: Color(0xFF0C1110),
    wallNear: Color(0xFF12302C),
    wallFar: Color(0x0012302C),
    island: Color(0xF21A2120),
    icon: Color(0xFFDBE4E2),
  );

  /// Sky's palette in the hue of [accent].
  static DesignPalette sky(Color accent, Brightness brightness) {
    final base = brightness == Brightness.dark ? _dark : _light;
    if (accent.toARGB32() == _teal.toARGB32()) return base;
    final from = HSLColor.fromColor(_teal), to = HSLColor.fromColor(accent);
    // A greyer accent makes a greyer page, never a more colourful one.
    final keep = (to.saturation / from.saturation).clamp(0.0, 1.0);
    Color turn(Color c) {
      final hsl = HSLColor.fromColor(c);
      return hsl
          .withHue((hsl.hue + to.hue - from.hue) % 360)
          .withSaturation(hsl.saturation * keep)
          .toColor();
    }

    Color on(Color bg, Color ink) => AppTheme.readableOn(bg, turn(ink), 4.5);
    final card = turn(base.card), soft = turn(base.soft);
    final unread = turn(base.unread);
    return DesignPalette(
      page: base.page == _light.page ? base.page : turn(base.page),
      card: card,
      ink: turn(base.ink),
      secondary: on(card, base.secondary),
      muted: on(card, base.muted),
      tabInk: on(card, base.tabInk),
      accent: accent,
      accentText: on(card, base.accentText),
      soft: soft,
      onSoft: on(soft, base.onSoft),
      ask: turn(base.ask),
      divider: turn(base.divider),
      paneLine: turn(base.paneLine),
      outline: turn(base.outline),
      avatar: turn(base.avatar),
      onAvatar: on(turn(base.avatar), base.onAvatar),
      unread: unread,
      onUnread: on(unread, base.onUnread),
      track: turn(base.track),
      switchOff: turn(base.switchOff),
      danger: base.danger,
      warningSoft: base.warningSoft,
      onWarningSoft: base.onWarningSoft,
      bubbleIn: turn(base.bubbleIn),
      bubbleOut: turn(base.bubbleOut),
      grab: turn(base.grab),
      wall: turn(base.wall),
      wallNear: turn(base.wallNear),
      wallFar: turn(base.wallFar),
      island: turn(base.island),
      icon: turn(base.icon),
    );
  }

  static DesignPalette of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    if (tokens == null || tokens.packId == DefaultThemePacks.skyId) {
      return sky(tokens?.accent ?? scheme.primary, scheme.brightness);
    }
    final card = Color.alphaBlend(
      ThemeSurface.color(context, SurfaceRole.card),
      theme.scaffoldBackgroundColor,
    );
    final warning = tokens.warning;
    final warm = Color.alphaBlend(warning.withValues(alpha: .18), card);
    return DesignPalette(
      page: theme.scaffoldBackgroundColor,
      card: card,
      ink: scheme.onSurface,
      secondary: scheme.onSurfaceVariant,
      muted: scheme.onSurfaceVariant,
      tabInk: scheme.onSurfaceVariant,
      accent: scheme.primary,
      accentText: AppTheme.readableOn(card, scheme.primary, 4.5),
      soft: scheme.secondaryContainer,
      onSoft: scheme.onSecondaryContainer,
      ask: Color.alphaBlend(
        scheme.secondaryContainer.withValues(alpha: .6),
        card,
      ),
      divider: scheme.outlineVariant.withValues(alpha: .55),
      paneLine: scheme.outlineVariant,
      outline: scheme.outlineVariant,
      avatar: scheme.secondaryContainer,
      onAvatar: scheme.onSecondaryContainer,
      unread: scheme.primary,
      onUnread: scheme.onPrimary,
      track: scheme.surfaceContainerHighest,
      switchOff: scheme.outlineVariant,
      danger: AppTheme.readableOn(card, tokens.danger, 4.5),
      warningSoft: warm,
      onWarningSoft: AppTheme.readableOn(warm, warning, 4.5),
      bubbleIn: scheme.surfaceContainerHigh,
      bubbleOut: scheme.primaryContainer,
      grab: scheme.outlineVariant,
      wall: theme.scaffoldBackgroundColor,
      wallNear: theme.scaffoldBackgroundColor.withValues(alpha: 0),
      wallFar: theme.scaffoldBackgroundColor.withValues(alpha: 0),
      island: card,
      icon: scheme.onSurface,
    );
  }

  /// [scheme] with Sky's colours in the Material roles, so what is drawn by
  /// Material itself (menus, dialogs, switches) matches the pages.
  ColorScheme inScheme(ColorScheme scheme) => scheme.copyWith(
    // Dark enough for the words on it, and for itself as words.
    primary: unread,
    onPrimary: onUnread,
    error: danger,
    onError: AppTheme.readableOn(danger, Colors.white, 4.5),
    onSurface: ink,
    onSurfaceVariant: secondary,
    surfaceContainerLowest: page,
    surfaceContainerHigh: card,
    primaryContainer: soft,
    onPrimaryContainer: onSoft,
    secondaryContainer: soft,
    onSecondaryContainer: onSoft,
    outlineVariant: outline,
  );
}

extension DesignPaletteContext on BuildContext {
  DesignPalette get palette => DesignPalette.of(this);

  /// The app's own design (Sky): white cards told apart from the page by tone.
  /// A pack with a look of its own keeps its shapes.
  bool get flatDesign => BuddyTokens.maybeOf(this)?.flatCards ?? false;
}
