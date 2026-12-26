import 'package:flutter/material.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/theme_surface.dart';
import 'glass_surface.dart';

/// What a panel that floats over the page sits on, with its shadow.
class FloatingPanelSurface extends StatelessWidget {
  const FloatingPanelSurface({
    super.key,
    required this.child,
    this.elevation = 0,
    this.menu = false,
  });

  final Widget child;
  final double elevation;

  /// A menu is a card over the page, not a page of its own.
  final bool menu;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final corners = BorderRadius.circular(
      style(menu ? ShapeProps.menu : ShapeProps.inner),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: style.shapeOf(corners),
        shadows: style.shadow(SurfaceProps.floatShadow, lift: elevation),
      ),
      child: GlassSurface(
        overlay: true,
        borderRadius: corners,
        color: menu ? context.surfaceColor(SurfaceRole.overlay) : null,
        child: child,
      ),
    );
  }
}
