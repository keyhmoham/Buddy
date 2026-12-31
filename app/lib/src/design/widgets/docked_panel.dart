import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/props/props.dart';
import '../layout/breakpoints.dart';
import '../theme/style_context.dart';
import '../tokens/app_surfaces.dart';
import 'app_sheet_scope.dart';
import 'glass_surface.dart';

/// Slides and fades an edge panel by its own width, in and out. [fromRight]
/// picks the edge it travels from.
class _DrawerMotion extends StatefulWidget {
  const _DrawerMotion({required this.animation, required this.child, required this.fromRight});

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

/// A full-height panel stuck to [edge] of the window.
///
/// The surface is Material and the full window tall. The panel slides and
/// fades in from its [edge] by its own width, and slides and fades back out
/// the same distance, like a navigation drawer. Tapping the remaining page
/// dismisses it.
class DockedPanelRoute<T> extends RawDialogRoute<T> {
  DockedPanelRoute({
    required BuildContext context,
    required WidgetBuilder builder,
    double width = 400,
    DockedEdge edge = DockedEdge.trailing,
    super.barrierDismissible,
    String barrierLabel = 'Close panel',
    super.settings,
  }) : super(
         barrierLabel: context.l10n.data(barrierLabel),
         barrierColor: AppSurfaces.barrierOf(context),
         transitionDuration: context.motion(250),
         pageBuilder: (context, animation, _) => _DockedPanel(
           animation: animation,
           width: width,
           edge: edge,
           child: Builder(builder: builder),
         ),
         transitionBuilder: (_, _, _, child) => child,
       );
}

class _DockedPanel extends StatelessWidget {
  const _DockedPanel({required this.animation, required this.width, required this.edge, required this.child});

  final Animation<double> animation;
  final double width;
  final DockedEdge edge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Beside the page's end, whichever way the page runs.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final fromRight = (edge == DockedEdge.trailing) != rtl;
    final size = MediaQuery.sizeOf(context);
    final panelWidth = math.min(width, size.width);
    final full = panelWidth >= size.width - 1;
    final corner = Radius.circular(context.style(ShapeProps.sheet));
    return Align(
      alignment: fromRight ? Alignment.centerRight : Alignment.centerLeft,
      // The slide child is the panel, so Offset(1, 0) travels [panelWidth],
      // not the window.
      child: _DrawerMotion(
        animation: animation,
        fromRight: fromRight,
        child: GlassSurface(
          overlay: true,
          borderRadius: full
              ? BorderRadius.zero
              : BorderRadius.horizontal(
                  left: fromRight ? corner : Radius.zero,
                  right: fromRight ? Radius.zero : corner,
                ),
          border: !full,
          child: SizedBox(
            width: panelWidth,
            height: size.height,
            child: AppSheetScope(docked: true, child: child),
          ),
        ),
      ),
    );
  }
}

/// Opens [builder] as a [DockedPanelRoute].
Future<T?> showDockedPanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double width = 400,
  DockedEdge edge = DockedEdge.trailing,
  bool barrierDismissible = true,
  String barrierLabel = 'Close panel',
}) => Navigator.of(context, rootNavigator: true).push<T>(
  DockedPanelRoute<T>(
    context: context,
    builder: builder,
    width: width,
    edge: edge,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
  ),
);

/// Opens a page of its own the way the platform does: pushed full screen on a phone, and on a wide screen slid in from the
/// trailing edge as a panel beside the page behind it (like the app's other panels). [builder] is a whole page (a Scaffold
/// with its own app bar and Back, which closes it either way).
///
/// This is for what has no address of its own, such as a picker that returns what was picked. A page that a person can
/// come back to has an address, and opens by it (`AppRoutes.open`).
Future<T?> showPageOrDock<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double width = 560,
  String barrierLabel = 'Close panel',
}) {
  if (MediaQuery.sizeOf(context).width < Breakpoints.expanded) {
    return Navigator.of(context, rootNavigator: true).push<T>(MaterialPageRoute<T>(builder: builder));
  }
  return showDockedPanel<T>(context: context, width: width, barrierLabel: barrierLabel, builder: builder);
}
