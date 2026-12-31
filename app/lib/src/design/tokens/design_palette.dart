import 'package:flutter/material.dart';

import '../customization/prop.dart';
import '../customization/props/color_props.dart';
import '../standards/contrast.dart';

/// The colours the app's pages are drawn with, by what they are for. A page
/// asks for a role and never for a colour; the theme decides what it is.
@immutable
class DesignPalette {
  const DesignPalette(this.brightness, this._colors);

  final Brightness brightness;
  final Map<String, Object?> _colors;

  /// The accent every new install starts with: Tooti's blue, also the colour of its icon.
  static const standardAccent = Color(0xFF1976D2);

  /// The accent the page palettes were first drawn with; every other accent turns them.
  static const drawnAccent = Color(0xFF0D9488);

  Color _of(ColorProp role) => _colors[role.path]! as Color;

  /// Behind everything, and what lies on it.
  Color get page => _of(ColorProps.page);
  Color get card => _of(ColorProps.card);

  /// A bar while something is scrolled under it: Material 3's
  /// `surfaceContainer`, measured from the page, as here that lies between the
  /// bar and the cards. Apart from both in light and in dark.
  Color get lifted => Color.alphaBlend(ink.withValues(alpha: brightness == Brightness.dark ? .15 : .07), page);

  /// Behind what is typed.
  Color get field => _of(ColorProps.field);

  /// Text: what is read first, the second line, and icons, times and hints.
  Color get ink => _of(ColorProps.ink);
  Color get secondary => _of(ColorProps.secondary);
  Color get muted => _of(ColorProps.muted);
  Color get tabInk => _of(ColorProps.tabInk);

  /// Fills with nothing written on them: rings, switches, dots.
  Color get accent => _of(ColorProps.accent);
  Color get secondaryAccent => _of(ColorProps.secondaryAccent);

  /// The accent as text, dark enough to read on a card and on the page.
  Color get accentText => _of(ColorProps.accentText);

  /// The quiet accent behind a chosen tab, a row's button and an icon.
  Color get soft => _of(ColorProps.soft);
  Color get onSoft => _of(ColorProps.onSoft);
  Color get ask => _of(ColorProps.ask);

  /// Between two rows, and around a chip.
  Color get divider => _of(ColorProps.divider);
  Color get outline => _of(ColorProps.outline);

  /// Between two panes of a wide window, and beside its rail.
  Color get paneLine => _of(ColorProps.paneLine);
  Color get avatar => _of(ColorProps.avatar);
  Color get onAvatar => _of(ColorProps.onAvatar);

  /// The main button, and what is new.
  Color get unread => _of(ColorProps.unread);
  Color get onUnread => _of(ColorProps.onUnread);

  /// The part of a ring that is not done yet.
  Color get track => _of(ColorProps.track);

  /// A switch that is off, behind its white knob.
  Color get switchOff => _of(ColorProps.switchOff);

  /// What state something is in; the same in every theme.
  Color get success => _of(ColorProps.success);
  Color get warning => _of(ColorProps.warning);
  Color get danger => _of(ColorProps.danger);
  Color get warningSoft => _of(ColorProps.warningSoft);
  Color get onWarningSoft => _of(ColorProps.onWarningSoft);

  /// A chat's messages: theirs and yours, and the text on them.
  Color get bubbleIn => _of(ColorProps.bubbleIn);
  Color get bubbleOut => _of(ColorProps.bubbleOut);
  Color get onBubbleIn => _of(ColorProps.onBubbleIn);
  Color get onBubbleOut => _of(ColorProps.onBubbleOut);

  /// The handle of a sheet.
  Color get grab => _of(ColorProps.grab);

  /// Behind a chat, with a glow near its top end and one near its bottom start.
  Color get wall => _of(ColorProps.wall);
  Color get wallNear => _of(ColorProps.wallNear);
  Color get wallFar => _of(ColorProps.wallFar);

  /// What floats over that wall: the header's parts and the composer.
  Color get island => _of(ColorProps.island);

  /// An icon that is a button.
  Color get icon => _of(ColorProps.icon);

  /// Over the page while a panel is open.
  Color get barrier => _of(ColorProps.barrier);

  /// [scheme] with these colours in the Material roles, so what is drawn by
  /// Material itself (menus, dialogs, switches) matches the pages.
  ColorScheme inScheme(ColorScheme scheme) => scheme.copyWith(
    // Dark enough for the words on it, and for itself as words.
    primary: unread,
    onPrimary: onUnread,
    error: danger,
    onError: readableOn(danger, Colors.white, 4.5),
    onSurface: ink,
    onSurfaceVariant: secondary,
    surface: card,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: page,
    surfaceContainerHigh: card,
    primaryContainer: soft,
    onPrimaryContainer: onSoft,
    secondaryContainer: soft,
    onSecondaryContainer: onSoft,
    outlineVariant: outline,
  );
}
