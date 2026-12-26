import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/props/props.dart';
import '../layout/breakpoints.dart';
import '../theme/style_context.dart';
import '../tokens/app_surfaces.dart';
import 'app_sheet.dart';
import 'glass_surface.dart';

/// Slides and fades an edge panel by its own width, in and out. [fromRight]
/// picks the edge it travels from.
class _DrawerMotion extends StatefulWidget {
  const _DrawerMotion({
    required this.animation,
    required this.child,
    required this.fromRight,
  });

  final Animation<double> animation;
  final Widget child;
  final bool fromRight;

  @override
  State<_DrawerMotion> createState() => _DrawerMotionState();
}

class _DrawerMotionState extends State<_DrawerMotion> {
  late final CurvedAnimation _motion = CurvedAnimation(
    parent: widget.animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: Offset(widget.fromRight ? 1 : -1, 0),
    end: Offset.zero,
  ).animate(_motion);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _motion,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Which edge a [showDockedPanel] sticks to.
enum DockedEdge { leading, trailing }

/// Opens [builder] as a full-height panel stuck to [edge].
///
/// The surface is Material and the full window tall. The panel slides and
/// fades in from its [edge] by its own width, and slides and fades back out
/// the same distance, like a navigation drawer. Tapping the remaining page
/// dismisses it.
Future<T?> showDockedPanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double width = 400,
  DockedEdge edge = DockedEdge.trailing,
  bool barrierDismissible = true,
  String barrierLabel = 'Close panel',
}) {
  // Beside the page's end, whichever way the page runs.
  final rtl = Directionality.of(context) == TextDirection.rtl;
  final fromRight = (edge == DockedEdge.trailing) != rtl;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: context.l10n.data(barrierLabel),
    barrierColor: AppSurfaces.barrierOf(context),
    transitionDuration: context.motion(250),
    pageBuilder: (routeContext, animation, __) {
      final size = MediaQuery.sizeOf(routeContext);
      final panelWidth = math.min(width, size.width);
      final full = panelWidth >= size.width - 1;
      final onTrailing = fromRight;
      final style = routeContext.style;
      final corner = Radius.circular(style(ShapeProps.sheet));
      final radius = full
          ? BorderRadius.zero
          : BorderRadius.horizontal(
              left: onTrailing ? corner : Radius.zero,
              right: onTrailing ? Radius.zero : corner,
            );
      // The slide child is the panel, so Offset(1, 0) travels [panelWidth],
      // not the window.
      Widget panel = GlassSurface(
        overlay: true,
        borderRadius: radius,
        border: !full,
        child: SizedBox(
          width: panelWidth,
          height: size.height,
          child: AppSheetScope(child: builder(routeContext)),
        ),
      );
      panel = _DrawerMotion(
        animation: animation,
        fromRight: fromRight,
        child: panel,
      );
      return Align(
        alignment: onTrailing ? Alignment.centerRight : Alignment.centerLeft,
        child: panel,
      );
    },
    transitionBuilder: (_, __, ___, child) => child,
  );
}

/// Opens a page of its own the way the platform does: pushed full screen on a phone, and on a wide screen slid in from the
/// trailing edge as a panel beside the page behind it (like the app's other panels). [builder] is a whole page (a Scaffold
/// with its own app bar and Back, which closes it either way).
Future<void> showPageOrDock(
  BuildContext context,
  WidgetBuilder builder, {
  double width = 560,
  String barrierLabel = 'Close panel',
}) {
  if (MediaQuery.sizeOf(context).width < Breakpoints.expanded) {
    return Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: builder));
  }
  return showDockedPanel<void>(
    context: context,
    width: width,
    barrierLabel: barrierLabel,
    builder: builder,
  );
}
