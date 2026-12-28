import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../layout/breakpoints.dart';
import '../theme/theme_chrome.dart';
import 'app_dialog.dart';
import 'app_sheet.dart';
import 'docked_panel.dart';
import 'glass_surface.dart';

/// Opens [child] as a bottom sheet on compact widths and as an animated
/// theme-styled [Dialog] bounded by [maxWidth] x [maxHeight] elsewhere. Without
/// a [heightFactor] the sheet is as tall as its content.
Future<T?> showAdaptivePanel<T>(
  BuildContext context,
  Widget child, {
  double maxWidth = 780,
  double maxHeight = 820,
  double breakpoint = 600,
  double? heightFactor = .94,
}) {
  if (MediaQuery.sizeOf(context).width < breakpoint) {
    return showAppSheet<T>(context, child, heightFactor: heightFactor);
  }
  return showAppDialog<T>(
    context: context,
    frosted: false,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassSurface(
        overlay: true,
        borderRadius: BorderRadius.circular(context.style(ShapeProps.dialog)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: child,
        ),
      ),
    ),
  );
}

/// Opens [child] as a responsive panel: a bottom sheet on compact widths,
/// and a full-height sheet stuck to the trailing edge on wider screens.
///
/// [maxHeight] is unused on desktop — the sheet is the window's full height.
Future<void> showFloatingPanel(
  BuildContext context,
  Widget child, {
  double maxWidth = 1180,
  double maxHeight = 780,
  String barrierLabel = 'Close panel',
}) {
  if (MediaQuery.sizeOf(context).width < Breakpoints.expanded) {
    return showAppSheet<void>(context, child, heightFactor: .94);
  }
  return showDockedPanel<void>(
    context: context,
    width: maxWidth,
    barrierLabel: barrierLabel,
    builder: (_) => child,
  ).then((_) {});
}
