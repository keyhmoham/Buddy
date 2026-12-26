import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../customization/theme_palette.dart';
import '../customization/theme_resolver.dart';
import 'material_theme.dart';
import 'style_context.dart';

/// Everything under this is drawn from the accent the theme has for [part];
/// from the accent of the app when it has none.
class PlaceAccent extends StatefulWidget {
  const PlaceAccent(this.part, {super.key, required this.child});
  final PartProp part;
  final Widget child;

  @override
  State<PlaceAccent> createState() => _PlaceAccentState();
}

class _PlaceAccentState extends State<PlaceAccent> {
  (AppStyle, Color)? _of;
  ThemeData? _theme;

  @override
  Widget build(BuildContext context) {
    final style = context.style, color = style(widget.part);
    if (color == null) {
      return Theme(data: Theme.of(context), child: widget.child);
    }
    // Drawing a whole design anew is not for every frame.
    final key = (style, color);
    if (_theme == null || !identical(_of?.$1, style) || _of?.$2 != color) {
      _of = key;
      _theme = materialTheme(
        ThemeResolver.resolve(
          style.pack,
          style.brightness,
          window: style.window,
          palette: ThemePaletteOption(id: 'place', label: '', accent: color),
        ),
      );
    }
    return Theme(data: _theme!, child: widget.child);
  }
}
