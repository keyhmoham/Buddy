import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import 'app_shape.dart';

/// What a surface *is*, not what colour it happens to be.
///
/// Widgets ask for a role; this file is the only place that decides how the
/// theme paints it.
enum SurfaceRole {
  /// The full-bleed page behind everything (tabs, screens, panes).
  page,

  /// A full-height region beside or above content: side rails, navigation
  /// panes, header bars. It is the ground the cards in it lie on; a line
  /// ([ThemeSurface.edge]) separates it from its neighbours.
  pane,

  /// A raised in-page container: cards, panels, list groups, tiles.
  card,

  /// Floating chrome that sits above content: menus, popups, dialogs,
  /// sheets, floating panels. Denser than a card so text stays legible.
  overlay,

  /// A recessed well inside a card or page: code, previews of files, places
  /// for a picture that is still loading.
  inset,

  /// A quieter [inset]: striping, hover rows, secondary wells.
  insetSoft,

  /// A control lifted out of a track or card: the chosen part of a choice.
  raised,
}

/// Paints a [SurfaceRole] in the theme that is on.
abstract final class ThemeSurface {
  static Color colorIn(
    AppStyle style,
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) {
    final p = style.palette;
    Color over(double light, double dark) =>
        (style.dark ? Colors.white : p.ink).withValues(
          alpha: style.dark ? dark : light,
        );
    switch (role) {
      case SurfaceRole.page:
      case SurfaceRole.pane:
        return p.page;
      case SurfaceRole.card:
        final card = p.card.withValues(alpha: style(SurfaceProps.cardOpacity));
        if (!selected && !wash) return card;
        return Color.alphaBlend(
          (accent ?? p.accent).withValues(alpha: selected ? .10 : .05),
          card,
        );
      case SurfaceRole.overlay:
        return p.card.withValues(alpha: style(SurfaceProps.overlayOpacity));
      case SurfaceRole.inset:
        return over(.05, .07);
      case SurfaceRole.insetSoft:
        return over(.03, .04);
      case SurfaceRole.raised:
        return p.unread.withValues(alpha: style.dark ? .22 : .12);
    }
  }

  static Color color(
    BuildContext context,
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) => colorIn(
    context.style,
    role,
    accent: accent,
    selected: selected,
    wash: wash,
  );

  /// The edge of [role] where a widget draws its own.
  static BorderSide edge(BuildContext context, SurfaceRole role) {
    final style = context.style;
    return switch (role) {
      SurfaceRole.page ||
      SurfaceRole.inset ||
      SurfaceRole.insetSoft ||
      SurfaceRole.raised => BorderSide.none,
      SurfaceRole.pane => BorderSide(color: style.palette.paneLine),
      SurfaceRole.card => style.line(ShapeProps.cardLine),
      SurfaceRole.overlay => style.line(ShapeProps.floatLine),
    };
  }

  /// A [BoxDecoration] for [role], where a `GlassSurface` cannot be used.
  static BoxDecoration decoration(
    BuildContext context,
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool elevated = false,
    bool wash = false,
    double? radiusOverride,
    BorderRadius? borderRadius,
  }) {
    final style = context.style;
    final fill = colorIn(
      style,
      role,
      accent: accent,
      selected: selected,
      wash: wash,
    );
    if (role == SurfaceRole.page || role == SurfaceRole.pane) {
      return BoxDecoration(color: fill);
    }
    final corners =
        borderRadius ?? context.corners(radiusOverride ?? AppShape.inner);
    if (role != SurfaceRole.card && role != SurfaceRole.overlay) {
      return BoxDecoration(color: fill, borderRadius: corners);
    }
    final floats = role == SurfaceRole.overlay || elevated;
    final line = selected
        ? BorderSide(
            color: (accent ?? style.palette.accent).withValues(alpha: .55),
            width: 1.5,
          )
        : edge(context, role);
    return BoxDecoration(
      color: fill,
      borderRadius: corners,
      border: line == BorderSide.none ? null : Border.fromBorderSide(line),
      boxShadow: style.shadow(
        floats ? SurfaceProps.floatShadow : SurfaceProps.cardShadow,
      ),
    );
  }
}

/// `context.surfaceColor(SurfaceRole.inset)` / `.surfaceDecoration(...)`.
extension SurfaceRoleContext on BuildContext {
  Color surfaceColor(
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool wash = false,
  }) => ThemeSurface.color(
    this,
    role,
    accent: accent,
    selected: selected,
    wash: wash,
  );

  BorderSide surfaceEdge(SurfaceRole role) => ThemeSurface.edge(this, role);

  BoxDecoration surfaceDecoration(
    SurfaceRole role, {
    Color? accent,
    bool selected = false,
    bool elevated = false,
    bool wash = false,
    double? radius,
    BorderRadius? borderRadius,
  }) => ThemeSurface.decoration(
    this,
    role,
    accent: accent,
    selected: selected,
    elevated: elevated,
    wash: wash,
    radiusOverride: radius,
    borderRadius: borderRadius,
  );
}
