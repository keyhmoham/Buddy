import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/customization/props/props.dart';
import 'package:tooti/src/design/customization/theme_pack.dart';

/// A theme whose cards, bars and sheets are all glass, on a page that glows.
final glassPack = ThemePack(
  meta: const ThemePackMeta(id: 'test.glass', name: 'Glass'),
  changes: ThemeChanges.of([
    SurfaceProps.cardOpacity.to(.7),
    SurfaceProps.overlayOpacity.to(.8),
    SurfaceProps.barOpacity.to(.7),
    SurfaceProps.blur.to(24),
    SurfaceProps.sheen.to(.4),
    SurfaceProps.backdrop.to(Backdrop.glow),
    SurfaceProps.avatarRing.to(AvatarRing.colours),
  ]),
  palettes: DefaultThemePacks.sky.palettes,
);
