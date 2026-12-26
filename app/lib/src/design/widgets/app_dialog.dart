import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_surfaces.dart';
import '../tokens/theme_surface.dart';
import 'glass_surface.dart';
import 'overlay_panels.dart';

/// Panels and dialogs appear in place. The animation arguments are unused.
Widget desktopFloatingPanelTransition(
  BuildContext context,
  Animation<double> animation,
  Widget child,
) => child;

/// Opens [builder]'s widget as a desktop modal with the shared bottom-to-top
/// motion. Prefer this over [showDialog] so every overlay matches.
///
/// When [frosted] is true (default) the dialog body is painted on
/// [GlassSurface]: [AlertDialog]s are flattened into the frost, plain content
/// is wrapped, and builders that already paint [FloatingPanelSurface] /
/// [GlassSurface] should pass `frosted: false`.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  String barrierLabel = 'Dismiss',
  bool frosted = true,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierLabel: context.l10n.data(barrierLabel),
  // Scrim is painted with the frost when [frosted]; otherwise the shared
  // barrier colour sits behind panels that already bring their own glass.
  barrierColor: frosted ? Colors.transparent : AppSurfaces.barrierOf(context),
  transitionDuration: Duration.zero,
  pageBuilder: (routeContext, animation, __) {
    final built = builder(routeContext);
    if (!frosted) {
      return desktopFloatingPanelTransition(routeContext, animation, built);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        // Dim + dismiss under the panel. Blur lives on the dialog shape
        // itself (see [_frostDialog]) so we do not Opacity-wrap a filter.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: barrierDismissible
              ? () => Navigator.of(routeContext).maybePop()
              : null,
          child: ColoredBox(color: AppSurfaces.barrierOf(routeContext)),
        ),
        desktopFloatingPanelTransition(
          routeContext,
          animation,
          _frostDialog(routeContext, built),
        ),
      ],
    );
  },
  // Motion is applied in [pageBuilder] so the scrim stays put.
  transitionBuilder: (_, __, ___, child) => child,
);

/// Puts [child] on the shared frosted dialog chrome.
Widget _frostDialog(BuildContext context, Widget child) {
  final radius = BorderRadius.circular(AppShape.cardOf(context));
  if (child is AlertDialog) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassSurface(
        alpha: AppSurfaces.overlayAlphaOf(context),
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: radius,
        child: _AlertDialogPane(dialog: child),
      ),
    );
  }
  if (child is Dialog) {
    // Already a Dialog — keep positioning, force clear chrome, frost body.
    final body = child.child ?? const SizedBox.shrink();
    if (body is GlassSurface || body is FloatingPanelSurface) {
      return child;
    }
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: child.insetPadding,
      alignment: child.alignment,
      child: GlassSurface(
        alpha: AppSurfaces.overlayAlphaOf(context),
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: radius,
        child: body,
      ),
    );
  }
  // Custom widgets (often build an AlertDialog themselves): frost the
  // backdrop behind a translucent themed dialog so blur still reads.
  return BackdropFilter(
    filter: ImageFilter.blur(
      sigmaX: AppSurfaces.blurSigmaOf(context),
      sigmaY: AppSurfaces.blurSigmaOf(context),
    ),
    child: Theme(
      data: Theme.of(context).copyWith(
        dialogTheme: Theme.of(context).dialogTheme.copyWith(
          backgroundColor: context.surfaceColor(SurfaceRole.overlay),
        ),
      ),
      child: child,
    ),
  );
}

/// AlertDialog layout without a nested [Dialog], so it can sit inside
/// [GlassSurface].
class _AlertDialogPane extends StatelessWidget {
  const _AlertDialogPane({required this.dialog});
  final AlertDialog dialog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = dialog.titleTextStyle ?? theme.textTheme.headlineSmall;
    final contentStyle = dialog.contentTextStyle ?? theme.textTheme.bodyMedium;
    final iconPadding =
        dialog.iconPadding ??
        const EdgeInsets.only(left: 24, top: 24, right: 24);
    final titlePadding =
        dialog.titlePadding ??
        EdgeInsets.fromLTRB(
          24,
          dialog.icon == null ? 24 : 0,
          24,
          dialog.content == null && dialog.actions == null ? 20 : 0,
        );
    final contentPadding =
        dialog.contentPadding ??
        EdgeInsets.fromLTRB(
          24,
          dialog.title == null && dialog.icon == null ? 20 : 16,
          24,
          dialog.actions == null ? 20 : 0,
        );
    final actionsPadding =
        dialog.actionsPadding ?? const EdgeInsets.fromLTRB(24, 16, 24, 16);
    final children = <Widget>[
      if (dialog.icon != null)
        Padding(
          padding: iconPadding,
          child: IconTheme.merge(
            data: IconThemeData(
              color: dialog.iconColor ?? theme.colorScheme.secondary,
              size: 24,
            ),
            child: dialog.icon!,
          ),
        ),
      if (dialog.title != null)
        Padding(
          padding: titlePadding,
          child: DefaultTextStyle(
            style: titleStyle!,
            textAlign: dialog.icon != null ? TextAlign.center : TextAlign.start,
            child: dialog.title!,
          ),
        ),
      if (dialog.content != null)
        Flexible(
          child: Padding(
            padding: contentPadding,
            child: DefaultTextStyle(
              style: contentStyle!,
              child: dialog.content!,
            ),
          ),
        ),
      if (dialog.actions != null && dialog.actions!.isNotEmpty)
        Padding(
          padding: actionsPadding,
          child: OverflowBar(
            alignment: dialog.actionsAlignment ?? MainAxisAlignment.end,
            spacing: 8,
            children: dialog.actions!,
          ),
        ),
    ];
    return ConstrainedBox(
      constraints:
          dialog.constraints ??
          const BoxConstraints(minWidth: 280, maxWidth: 560),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
