import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../customization/props/props.dart';
import '../layout/breakpoints.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import 'adaptive_sheet.dart';
import 'app_sheet_scope.dart';
import 'docked_panel.dart';
import 'glass_surface.dart';

export 'app_sheet_scope.dart';

/// Drag handle painted *inside* [GlassSurface] so it never sits on clear
/// Material chrome (Material's own handle is drawn above the builder).
class _AppSheetDragHandle extends StatelessWidget {
  const _AppSheetDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sheetTheme = theme.bottomSheetTheme;
    final size = sheetTheme.dragHandleSize ?? const Size(32, 4);
    final color = sheetTheme.dragHandleColor ?? theme.colorScheme.onSurfaceVariant.withValues(alpha: .4);
    return Container(
      // The sheet's own content, which drags too, starts 20 from the top.
      height: 20,
      width: double.infinity,
      padding: context.insets(const EdgeInsets.only(top: 8)),
      child: Align(
        alignment: Alignment.topCenter,
        child: Semantics(
          label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
          container: true,
          child: Container(
            width: size.width,
            height: size.height,
            decoration: ShapeDecoration(color: color, shape: context.style.shape(size.height / 2)),
          ),
        ),
      ),
    );
  }
}

/// Hugs [child] when it fits. When [child] is taller than the height the sheet
/// can give, clips to that height and scrolls vertically.
///
/// A child that already flexes or scrolls (an [Expanded] column, a [ListView])
/// keeps a bounded height and scrolls itself. A plain column of tiles is laid
/// out at its full height and scrolled here.
class _SheetScroll extends SingleChildRenderObjectWidget {
  const _SheetScroll({required Widget child}) : super(child: child);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSheetScroll();
}

class _RenderSheetScroll extends RenderProxyBox {
  VerticalDragGestureRecognizer? _drag;
  double _offset = 0;
  double _contentHeight = 0;
  bool _canScroll = false;

  double get _maxOffset => math.max(0, _contentHeight - size.height);

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (!_canScroll) return;
    if (event is PointerScrollEvent) {
      _setOffset(_offset + event.scrollDelta.dy);
      return;
    }
    if (event is PointerDownEvent) {
      _recognizer.addPointer(event);
    }
  }

  VerticalDragGestureRecognizer get _recognizer => _drag ??=
      VerticalDragGestureRecognizer(
          supportedDevices: const <PointerDeviceKind>{
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
          },
        )
        ..onUpdate = (details) {
          _setOffset(_offset - details.delta.dy);
        };

  void _setOffset(double next) {
    final clamped = next.clamp(0.0, _maxOffset);
    if (clamped == _offset) return;
    _offset = clamped;
    markNeedsPaint();
  }

  /// Flex children and real scroll views need the sheet's max height. A plain
  /// block of content reports its full height and can be scrolled here.
  bool _hasFlexOrViewport(RenderObject node) {
    var found = false;
    void walk(RenderObject current) {
      if (found) return;
      if (current is RenderViewport) {
        found = true;
        return;
      }
      if (current is RenderFlex) {
        current.visitChildren((child) {
          final data = child.parentData;
          if (data is FlexParentData && (data.flex ?? 0) > 0) found = true;
          if (!found) walk(child);
        });
        return;
      }
      current.visitChildren(walk);
    }

    walk(node);
    return found;
  }

  /// The height [node] would take if it were not clipped. Layout builders and
  /// viewports report nothing; the walk continues into a builder's child.
  double _contentExtent(RenderObject node, double width) {
    if (node is RenderViewport || width < 0) return 0;
    if (node is RenderBox) {
      try {
        final own = node.getMaxIntrinsicHeight(width);
        if (own.isFinite && own > 0) return own;
      } on FlutterError {
        return 0;
      }
    }
    var best = 0.0;
    node.visitChildren((child) {
      best = math.max(best, _contentExtent(child, width));
    });
    return best;
  }

  @override
  void performLayout() {
    final current = child;
    if (current == null) {
      size = constraints.smallest;
      _canScroll = false;
      _contentHeight = 0;
      return;
    }
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth;
    final maxH = constraints.maxHeight;
    final extent = _contentExtent(current, width);
    final flexing = _hasFlexOrViewport(current);
    if (!flexing && extent > maxH + 0.5 && maxH.isFinite) {
      // Give the child its full height so a tall column is not clipped, then
      // scroll that height inside the sheet.
      current.layout(BoxConstraints(minWidth: width, maxWidth: width, maxHeight: extent), parentUsesSize: true);
    } else {
      current.layout(constraints, parentUsesSize: true);
      final revealed = _contentExtent(current, width);
      final revealedFlex = _hasFlexOrViewport(current);
      if (!revealedFlex && revealed > maxH + 0.5 && maxH.isFinite) {
        current.layout(BoxConstraints(minWidth: width, maxWidth: width, maxHeight: revealed), parentUsesSize: true);
      }
    }
    final measured = current.size.height;
    _contentHeight = measured.isFinite ? measured : 0;
    size = constraints.constrain(Size(current.size.width.isFinite ? current.size.width : width, _contentHeight));
    _canScroll = _contentHeight > size.height + 0.5;
    _offset = _canScroll ? _offset.clamp(0.0, _maxOffset) : 0;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final current = child;
    if (current == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(0, -_offset),
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) {
        return current.hitTest(result, position: transformed);
      },
    );
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.translateByDouble(0, -_offset, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final current = child;
    if (current == null) return;
    if (!_canScroll) {
      context.paintChild(current, offset);
      return;
    }
    context.pushClipRect(needsCompositing, offset, Offset.zero & size, (PaintingContext context, Offset offset) {
      context.paintChild(current, offset + Offset(0, -_offset));
    });
  }

  @override
  void dispose() {
    _drag?.dispose();
    super.dispose();
  }
}

/// Desktop scrollbars are drawn on the trailing edge. A sheet often scrolls
/// as a whole and also contains a panel that scrolls on its own; without a
/// gutter those thumbs share one edge and the outer thumb takes the drag.
const _sheetScrollbarGutter = 14.0;

class _SheetScrollBehavior extends MaterialScrollBehavior {
  const _SheetScrollBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }
    switch (getPlatform(context)) {
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return Scrollbar(
          controller: details.controller,
          child: Padding(
            padding: const EdgeInsets.only(right: _sheetScrollbarGutter),
            child: child,
          ),
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return child;
    }
  }
}

/// Opens [child] as a frosted glass modal bottom sheet. The sheet itself
/// paints [GlassSurface] (including the drag handle); content containers
/// inside should pass `embedded: true` / read [AppSheetScope] so their
/// bodies stay transparent.
///
/// Every sheet shares one behaviour (see [showAdaptiveSheet]): a sheet whose
/// content is taller than 2/3 of the screen opens full screen and can be
/// dragged to 2/3, back to full screen, or down to close, its top corners
/// straightening as it reaches the top edge; a shorter sheet hugs its content.
/// The body scrolls inside the sheet when it is taller than the sheet.
///
/// [heightFactor] marks a sheet as always expandable (it used to fix the
/// height to that share of the screen) and opens it at that share of the
/// screen, never lower than 2/3. The content ends above the keyboard, unless
/// [aboveKeyboard] is off because it makes room itself. On a wide screen it is
/// at most [maxWidth] wide, in the middle. [isScrollControlled] is accepted for
/// existing callers.
Future<T?> showAppSheet<T>(
  BuildContext context,
  Widget child, {
  double? heightFactor,
  bool isScrollControlled = false,
  bool showDragHandle = true,
  bool fullScreen = true,
  bool aboveKeyboard = true,
  double maxWidth = 640,
}) {
  // A page-like sheet on a wide window is a panel beside the page, like the
  // profile; only a sheet that is meant to fill the window (a file, the
  // assistant) stays at the bottom.
  final fillsWindow = maxWidth.isInfinite || !aboveKeyboard;
  if (!fillsWindow && MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
    return showDockedPanel<T>(
      context: context,
      width: math.max(440, maxWidth),
      builder: (_) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: _SheetScroll(child: child),
        ),
      ),
    );
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    appSheetRoute<T>(
      context,
      child,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      heightFactor: heightFactor,
      showDragHandle: showDragHandle,
      fullScreen: fullScreen,
      aboveKeyboard: aboveKeyboard,
      maxWidth: maxWidth,
    ),
  );
}

/// The bottom sheet of [showAppSheet] as a route, for a page that is one
/// ([settings]).
Route<T> appSheetRoute<T>(
  BuildContext context,
  Widget child, {
  RouteSettings? settings,
  CapturedThemes? themes,
  double? heightFactor,
  bool showDragHandle = true,
  bool fullScreen = true,
  bool aboveKeyboard = true,
  double maxWidth = 640,
}) => adaptiveSheetRoute<T>(
  context,
  settings: settings,
  themes: themes,
  maxWidth: maxWidth,
  cornerRadius: context.style(ShapeProps.sheet),
  alwaysExpandable: heightFactor != null,
  aboveKeyboard: aboveKeyboard,
  initialExtent: fullScreen ? 1 : (heightFactor ?? 1),
  handle: showDragHandle ? const _AppSheetDragHandle(key: ValueKey('app-sheet-handle')) : null,
  surface: (context, radius, content) =>
      GlassSurface(overlay: true, borderRadius: radius, border: false, child: content),
  body: ScrollConfiguration(
    behavior: const _SheetScrollBehavior(),
    child: _SheetScroll(child: AppSheetScope(child: child)),
  ),
);
