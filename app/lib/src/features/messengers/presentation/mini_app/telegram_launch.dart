import 'package:flutter/material.dart';

/// What this client says it can do. Telegram pages read it from `tgWebAppVersion` and hide what
/// is newer; 7.10 is the last release before fullscreen, storage and sensors, which are not built.
const miniAppVersion = '7.10';

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The colours a Telegram mini app asks for (`themeParams`), taken from the app's own theme so the
/// page looks like the rest of the app.
Map<String, String> telegramThemeParams(ThemeData theme) {
  final s = theme.colorScheme;
  return {
    'bg_color': _hex(s.surface),
    'text_color': _hex(s.onSurface),
    'hint_color': _hex(s.onSurfaceVariant),
    'link_color': _hex(s.primary),
    'button_color': _hex(s.primary),
    'button_text_color': _hex(s.onPrimary),
    'secondary_bg_color': _hex(s.surfaceContainerLow),
    'header_bg_color': _hex(s.surface),
    'bottom_bar_bg_color': _hex(s.surfaceContainer),
    'accent_text_color': _hex(s.primary),
    'section_bg_color': _hex(s.surface),
    'section_header_text_color': _hex(s.primary),
    'section_separator_color': _hex(s.outlineVariant),
    'subtitle_text_color': _hex(s.onSurfaceVariant),
    'destructive_text_color': _hex(s.error),
  };
}

/// The address to load: the one the network signed (its `#tgWebAppData=…` part carries who the
/// person is and is the whole of the login), plus the launch parameters the network leaves to the
/// client: version, platform and theme. A parameter the address already has is kept.
String telegramLaunchUrl(String signed, {required Map<String, String> theme, String platform = 'web'}) {
  final i = signed.indexOf('#');
  final base = i < 0 ? signed : signed.substring(0, i);
  final hash = i < 0 ? '' : signed.substring(i + 1);
  final have = <String>{
    for (final part in hash.split('&'))
      if (part.isNotEmpty) part.split('=').first,
  };
  final parts = <String>[
    if (hash.isNotEmpty) hash,
    if (!have.contains('tgWebAppVersion')) 'tgWebAppVersion=$miniAppVersion',
    if (!have.contains('tgWebAppPlatform')) 'tgWebAppPlatform=$platform',
    if (!have.contains('tgWebAppThemeParams'))
      'tgWebAppThemeParams=${Uri.encodeComponent(_json(theme))}',
  ];
  return '$base#${parts.join('&')}';
}

String _json(Map<String, String> m) =>
    '{${m.entries.map((e) => '"${e.key}":"${e.value}"').join(',')}}';
