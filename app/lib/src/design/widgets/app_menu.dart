import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_surfaces.dart';
import 'app_dialog.dart';
import 'app_sheet.dart';
import 'floating_panel_surface.dart';
import 'glass_surface.dart';

/// Opens a compact picker or action list: a bottom sheet on phones and, on
/// desktop, a floating panel pinned to the control that opened it.
///
/// Pass [anchor] (the button / row) or [anchorRect] / [anchorPoint] (e.g. a
/// long-press). Without an anchor the panel stays centered, for callers that
/// have no clear trigger geometry.
Future<T?> showAppPicker<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxWidth = 420,
  double maxHeight = 480,
  bool isScrollControlled = false,
  bool showDragHandle = true,
  double breakpoint = 600,
  BuildContext? anchor,
  Rect? anchorRect,
  Offset? anchorPoint,
}) {
  if (MediaQuery.sizeOf(context).width < breakpoint) {
    return showAppSheet<T>(
      context,
      Builder(builder: builder),
      isScrollControlled: isScrollControlled,
      showDragHandle: showDragHandle,
    );
  }

  final resolved = _resolvePickerAnchor(
    anchor: anchor,
    anchorRect: anchorRect,
    anchorPoint: anchorPoint,
  );
  if (resolved == null) {
    return showAppDialog<T>(
      context: context,
      frosted: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassSurface(
          overlay: true,
          borderRadius: BorderRadius.circular(context.style(ShapeProps.dialog)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: maxHeight,
            ),
            child: builder(ctx),
          ),
        ),
      ),
    );
  }

  final mq = MediaQuery.of(context);
  final pad = EdgeInsets.only(
    left: math.max(12, mq.padding.left),
    right: math.max(12, mq.padding.right),
    top: math.max(12, mq.padding.top),
    bottom: math.max(12, mq.padding.bottom),
  );
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.dismiss,
    barrierColor: AppSurfaces.barrierOf(context),
    transitionDuration: Duration.zero,
    pageBuilder: (routeContext, _, _) => CustomSingleChildLayout(
      delegate: _AnchoredPickerLayout(
        anchor: resolved,
        padding: pad,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      ),
      child: FloatingPanelSurface(
        elevation: 8,
        child: Material(
          type: MaterialType.transparency,
          child: builder(routeContext),
        ),
      ),
    ),
    transitionBuilder: (routeContext, animation, _, child) =>
        desktopFloatingPanelTransition(routeContext, animation, child),
  );
}

/// Frosted popup menu anchored like Material [showMenu]. Prefer this (or
/// [AppPopupMenuButton]) over raw [PopupMenuButton] so menus share glass.
Future<T?> showAppMenu<T>({
  required BuildContext context,
  required RelativeRect position,
  required List<PopupMenuEntry<T>> items,
  double minWidth = 168,
  double maxWidth = 320,
}) {
  final mq = MediaQuery.of(context);
  final overlaySize = Overlay.of(context).context.size ?? mq.size;
  // [RelativeRect] is relative to the overlay; convert to a global anchor.
  final anchor = Rect.fromLTRB(
    position.left,
    position.top,
    overlaySize.width - position.right,
    overlaySize.height - position.bottom,
  );
  final pad = EdgeInsets.only(
    left: math.max(8, mq.padding.left),
    right: math.max(8, mq.padding.right),
    top: math.max(8, mq.padding.top),
    bottom: math.max(8, mq.padding.bottom),
  );
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.dismiss,
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    pageBuilder: (routeContext, _, _) => CustomSingleChildLayout(
      delegate: _AnchoredPickerLayout(
        anchor: anchor,
        padding: pad,
        maxWidth: maxWidth,
        maxHeight: math.min(480, mq.size.height - pad.vertical),
      ),
      child: FloatingPanelSurface(
        elevation: 4,
        menu: true,
        child: Material(
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minWidth, maxWidth: maxWidth),
            child: Semantics(
              role: SemanticsRole.menu,
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              child: SingleChildScrollView(
                padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
                child: ListBody(children: [for (final entry in items) entry]),
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (routeContext, animation, _, child) =>
        desktopFloatingPanelTransition(routeContext, animation, child),
  );
}

/// Drop-in frosted replacement for [PopupMenuButton].
/// One row a menu takes over from a bar's icon button: its icon, its label and what it does.
class MenuAction {
  const MenuAction({required this.icon, required this.label, required this.onTap});

  final Widget icon;
  final String label;
  final VoidCallback onTap;
}

/// [showAppMenu] under the button [anchor] is.
Future<T?> showButtonMenu<T>(
  BuildContext anchor,
  List<PopupMenuEntry<T>> items,
) {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay =
      Overlay.of(anchor).context.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  return showAppMenu<T>(
    context: anchor,
    position: RelativeRect.fromRect(at, Offset.zero & overlay.size),
    items: items,
  );
}

/// One line of a menu: an icon and what it does.
PopupMenuItem<T> menuItem<T>(
  T value,
  IconData icon,
  String label, {
  bool danger = false,
}) => PopupMenuItem<T>(
  value: value,
  child: Builder(
    builder: (context) {
      final ink = danger ? context.palette.danger : context.palette.ink;
      return Row(
        children: [
          Icon(icon, size: context.iconSize(20), color: ink),
          SizedBox(width: context.space(12)),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: context.text.body, color: ink),
            ),
          ),
        ],
      );
    },
  ),
);

class AppPopupMenuButton<T> extends StatelessWidget {
  const AppPopupMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.onCanceled,
    this.tooltip,
    this.icon,
    this.iconSize,
    this.child,
    this.enabled = true,
    this.padding = const EdgeInsets.all(8),
    this.splashRadius,
    this.style,
  }) : assert(
         icon == null || child == null,
         'Only one of icon or child may be given.',
       );

  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final PopupMenuCanceled? onCanceled;
  final String? tooltip;
  final Widget? icon;
  final double? iconSize;
  final Widget? child;
  final bool enabled;
  final EdgeInsetsGeometry padding;
  final double? splashRadius;
  final ButtonStyle? style;

  /// The same menu with [actions] as its first rows, above a divider: what a bar shows as icon buttons, folded in.
  AppPopupMenuButton<Object?> withActions(List<MenuAction> actions) {
    if (actions.isEmpty) {
      return AppPopupMenuButton<Object?>(
      key: key,
      itemBuilder: (c) => [for (final e in itemBuilder(c)) e as PopupMenuEntry<Object?>],
      onSelected: onSelected == null ? null : (v) => onSelected!(v as T),
      onCanceled: onCanceled,
      tooltip: tooltip,
      icon: icon,
      iconSize: iconSize,
      enabled: enabled,
      padding: padding,
      splashRadius: splashRadius,
      style: style,
      child: child,
    );
    }
    return AppPopupMenuButton<Object?>(
      key: key,
      itemBuilder: (c) => [
        for (final a in actions)
          PopupMenuItem<Object?>(
            value: a,
            child: Row(children: [a.icon, SizedBox(width: c.space(12)), Flexible(child: Text(a.label))]),
          ),
        const PopupMenuDivider(),
        for (final e in itemBuilder(c)) e as PopupMenuEntry<Object?>,
      ],
      onSelected: (v) {
        if (v is MenuAction) {
          v.onTap();
        } else {
          onSelected?.call(v as T);
        }
      },
      onCanceled: onCanceled,
      tooltip: tooltip,
      icon: icon,
      iconSize: iconSize,
      enabled: enabled,
      padding: padding,
      splashRadius: splashRadius,
      style: style,
      child: child,
    );
  }

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(
      box.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final position = RelativeRect.fromRect(
      Rect.fromPoints(topLeft, bottomRight),
      Offset.zero & overlay.size,
    );
    final value = await showAppMenu<T>(
      context: context,
      position: position,
      items: itemBuilder(context),
    );
    if (!context.mounted) return;
    if (value == null) {
      onCanceled?.call();
    } else {
      onSelected?.call(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (child != null) {
      return InkWell(
        onTap: enabled ? () => _open(context) : null,
        customBorder: context.style.shape(AppShape.controlOf(context)),
        child: child,
      );
    }
    return IconButton(
      onPressed: enabled ? () => _open(context) : null,
      tooltip: tooltip,
      padding: padding,
      splashRadius: splashRadius,
      iconSize: iconSize,
      style: style,
      icon: icon ?? const Icon(AppIcons.more),
    );
  }
}

/// Global rect of the widget / point that opened a desktop picker.
Rect? _resolvePickerAnchor({
  BuildContext? anchor,
  Rect? anchorRect,
  Offset? anchorPoint,
}) {
  if (anchorRect != null) return anchorRect;
  if (anchorPoint != null) {
    return Rect.fromCenter(center: anchorPoint, width: 1, height: 1);
  }
  if (anchor == null || !anchor.mounted) return null;
  final box = anchor.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Places a picker under its anchor when there is room, otherwise above, and
/// keeps it on screen.
class _AnchoredPickerLayout extends SingleChildLayoutDelegate {
  _AnchoredPickerLayout({
    required this.anchor,
    required this.padding,
    required this.maxWidth,
    required this.maxHeight,
  });

  final Rect anchor;
  final EdgeInsets padding;
  final double maxWidth;
  final double maxHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxW = math.min(
      maxWidth,
      math.max(0.0, constraints.maxWidth - padding.horizontal),
    );
    final maxH = math.min(
      maxHeight,
      math.max(0.0, constraints.maxHeight - padding.vertical),
    );
    return BoxConstraints(maxWidth: maxW, maxHeight: maxH);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const gap = 6.0;
    final spaceBelow = size.height - padding.bottom - anchor.bottom - gap;
    final spaceAbove = anchor.top - padding.top - gap;
    final double top;
    if (childSize.height <= spaceBelow || spaceBelow >= spaceAbove) {
      top = anchor.bottom + gap;
    } else {
      top = anchor.top - childSize.height - gap;
    }
    // Prefer the anchor's leading edge; clamp so the panel stays on screen.
    final maxLeft = size.width - padding.right - childSize.width;
    final left = anchor.left
        .clamp(padding.left, math.max(padding.left, maxLeft))
        .toDouble();
    final maxTop = size.height - padding.bottom - childSize.height;
    final clampedTop = top
        .clamp(padding.top, math.max(padding.top, maxTop))
        .toDouble();
    return Offset(left, clampedTop);
  }

  @override
  bool shouldRelayout(covariant _AnchoredPickerLayout old) =>
      old.anchor != anchor ||
      old.padding != padding ||
      old.maxWidth != maxWidth ||
      old.maxHeight != maxHeight;
}
