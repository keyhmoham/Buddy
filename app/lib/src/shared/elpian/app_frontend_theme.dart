import 'package:flutter/material.dart';

import '../../design/customization/app_style.dart';
import '../../design/customization/props/color_props.dart';
import '../../design/customization/props/shape_props.dart';
import '../../design/standards/contrast.dart';

/// Injects the app's colour / shape system into Elpian frontends as a JSON
/// stylesheet of semantic classes. Guest JS uses `className: 'primary'`,
/// `className: 'panel'`, … so explorers and theme panels follow the host pack
/// (including unified accent and optional part overrides).
class AppFrontendTheme {
  static String _hex(Color c) {
    final v = (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '#$v';
  }

  /// Semantic classes mapped onto the host [theme] (the app's own design when
  /// none is given). Keep the keys stable so guest bundles reference them
  /// by name.
  static Map<String, String> _tokens(ThemeData? theme) {
    final style =
        theme?.extension<AppStyle>() ??
        AppStyle.standard(theme?.brightness ?? Brightness.dark);
    final p = style.palette;
    final scheme = theme?.colorScheme;
    final base = <String, String>{
      'bg': _hex(p.page),
      'nav': _hex(scheme?.surfaceContainer ?? p.card),
      'panel': _hex(scheme?.surfaceContainerHighest ?? p.field),
      'card': _hex(p.card),
      'border': _hex(p.outline),
      'primary': _hex(p.accent),
      'accent': _hex(p.secondaryAccent),
      'secondary': _hex(p.secondaryAccent),
      'success': _hex(p.success),
      'warning': _hex(p.warning),
      'danger': _hex(p.danger),
      'fg': _hex(p.ink),
      'muted': _hex(p.secondary),
      'onPrimary': _hex(readableOn(p.accent, p.onUnread, 4.5)),
      'radiusControl': style(ShapeProps.control).toStringAsFixed(0),
      'radiusCard': style(ShapeProps.inner).toStringAsFixed(0),
      // Part accents: guests can target .part-nav, .part-feed, …
      for (final part in ColorProps.parts)
        'part-${part.partName}': _hex(style.accentOf(part)),
    };
    for (final e in style.bridges.elpian.entries) {
      if (e.value.startsWith('#')) base[e.key] = e.value;
    }
    return base;
  }

  /// A JSON stylesheet (rules + shared helpers) that [ElpianVmWidget] loads
  /// via its `stylesheet` parameter. See JsonStylesheetParser.
  static Map<String, dynamic> stylesheet([ThemeData? theme]) {
    final t = _tokens(theme);
    final controlR = t['radiusControl'] ?? '16';
    final cardR = t['radiusCard'] ?? '28';
    return {
      'rules': [
        for (final entry in t.entries)
          if (entry.key.startsWith('radius'))
            {
              'selector': '.${entry.key}',
              'styles': {'borderRadius': entry.value},
            }
          else if (entry.key == 'bg' ||
              entry.key == 'nav' ||
              entry.key == 'panel' ||
              entry.key == 'card' ||
              entry.key.startsWith('part-'))
            {
              'selector': '.${entry.key}',
              'styles': {
                if (entry.key.startsWith('part-'))
                  'color': entry.value
                else
                  'backgroundColor': entry.value,
              },
            }
          else if (!entry.key.startsWith('radius'))
            {
              'selector': '.${entry.key}',
              'styles': {'color': entry.value},
            },
        {
          'selector': '.panel-card',
          'styles': {
            'backgroundColor': t['card'] ?? '',
            'borderRadius': cardR,
          },
        },
        {
          'selector': '.chip',
          'styles': {
            'backgroundColor': t['panel'] ?? '',
            'borderRadius': controlR,
          },
        },
        {
          'selector': '.btn-primary',
          'styles': {
            'backgroundColor': t['primary'] ?? '',
            'color': t['onPrimary'] ?? '#FFFFFF',
            'borderRadius': controlR,
          },
        },
        {
          'selector': '.btn-ghost',
          'styles': {
            'backgroundColor': t['panel'] ?? '',
            'color': t['fg'] ?? '',
            'borderRadius': controlR,
          },
        },
        {
          'selector': '.divider',
          'styles': {'borderColor': t['border'] ?? '', 'borderWidth': '1'},
        },
        // Fill helpers for part accents (background, not ink).
        for (final part in ColorProps.parts)
          {
            'selector': '.fill-${part.partName}',
            'styles': {
              'backgroundColor': t['part-${part.partName}'] ?? t['primary']!,
              'borderRadius': controlR,
            },
          },
      ],
    };
  }
}
