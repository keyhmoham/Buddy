import '../../core/l10n/l10n.dart';
import 'default_theme_packs.dart';
import 'props/props.dart';
import 'theme_changes.dart';

/// Well known looks by name, without their colours: what a new theme can
/// start from.
abstract final class DesignStyles {
  /// The names in the order they are offered. The first is the app's own.
  static const names = [
    'material_expressive',
    'material',
    'fluent',
    'cupertino',
    'flat',
    'neo_brutal',
    'glass',
    'dense_modern',
  ];

  /// The changes of [name]; none for the app's own design or a name nobody
  /// knows.
  static ThemeChanges of(String name) => switch (name) {
    'material' => ThemeChanges.of([
      ...DefaultThemePacks.corners(16),
      TextProps.strongWeight.to(500),
      ShapeProps.avatar.to(.5),
      LayoutProps.navigation.to(NavigationLook.attached),
      MotionProps.curve.to(MotionCurve.standard),
    ]),
    'fluent' => _shapeOf(DefaultThemePacks.fluent.changes),
    'cupertino' => _shapeOf(DefaultThemePacks.cupertino.changes),
    'flat' => ThemeChanges.of([
      ...DefaultThemePacks.corners(12, button: 8),
      SurfaceProps.floatShadow.to(0),
      ShapeProps.floatLine.to(1),
      ChatProps.wall.to(ChatWall.plain),
    ]),
    'neo_brutal' => _shapeOf(DefaultThemePacks.neoBrutal.changes),
    'glass' => ThemeChanges.of([
      SurfaceProps.blur.to(24),
      SurfaceProps.overlayOpacity.to(.86),
      SurfaceProps.barOpacity.to(.75),
      SurfaceProps.sheen.to(.4),
      SurfaceProps.backdrop.to(Backdrop.glow),
    ]),
    'dense_modern' => _shapeOf(DefaultThemePacks.compact.changes),
    _ => const ThemeChanges(),
  };

  static ThemeChanges _shapeOf(ThemeChanges c) => c.where(isShape);

  /// Whether a change belongs to the look of a design and not to its colours.
  static bool isShape(String path) =>
      Props.byPath[path]?.group != PropGroup.color;

  /// What a person reads for [name].
  static String labelOf(String name) => switch (name) {
    'material_expressive' => inLanguage('Buddy', 'بادی'),
    'material' => 'Material',
    'fluent' => 'Fluent',
    'cupertino' => 'Cupertino',
    'flat' => inLanguage('Flat', 'تخت'),
    'neo_brutal' => inLanguage('Neo-brutalist', 'نئوبروتالیست'),
    'glass' => inLanguage('Glass', 'شیشه‌ای'),
    'dense_modern' => inLanguage('Compact', 'فشرده'),
    _ => name,
  };
}
