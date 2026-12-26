import 'dart:convert';

import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';

/// A pack whose cards, fields and buttons are liquid glass too. Sky keeps its
/// glass to the bars that float; an installed pack can still ask for all of it.
final glassPack = () {
  final json = jsonDecode(DefaultThemePacks.sky.encode()) as Map;
  (json['meta'] as Map)['id'] = 'test.glass';
  (json['graphics'] as Map)
    ..remove('flat_cards')
    ..['halo_style'] = 'gradient'
    ..['halo_scale'] = .5
    ..['atmosphere'] = 'mist';
  return ThemePack.decode(jsonEncode(json));
}();
