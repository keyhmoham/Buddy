import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../elpian/core/media.dart' show ElpianMediaScope;
import '../../../shared/app_dependencies.dart';
import '../../../shared/files/file_types.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk/presentation/floating_desk.dart';
import '../../tools/presentation/runtime/tool_media.dart';
import 'workspace_desk.dart';

/// A pinned result shown with a tool's app: the app runs once the pin is
/// opened, not in the preview.
/// A pinned web page: it loads when opened, not in the preview.
class WebPinPreview extends StatelessWidget {
  const WebPinPreview({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.globe, color: scheme.primary, size: context.iconSize(32)),
          SizedBox(height: context.space(8)),
          Text(
            title.isEmpty ? context.l10n.webPage : title,
            style: TextStyle(fontWeight: context.weight(700)),
          ),
          Text(
            context.l10n.anInteractivePageOfTheSpace,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// A workspace file's icon, name and folder: a pinned file, or a file
/// window as a phone-board widget.
class FilePreview extends StatelessWidget {
  const FilePreview({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = path.split('/').last;
    final type = FileType.of(name);
    final folder = path.substring(0, path.length - name.length);
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(10)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(type.icon, color: type.color, size: context.iconSize(32)),
              SizedBox(height: context.space(8)),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: context.weight(700)),
                ),
              ),
              Text(
                folder,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppPinPreview extends StatelessWidget {
  const AppPinPreview({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.miniApps, color: scheme.primary, size: context.iconSize(32)),
          SizedBox(height: context.space(8)),
          Text(
            name.isEmpty ? context.l10n.thisApp : name,
            style: TextStyle(fontWeight: context.weight(700)),
          ),
          Text(
            context.l10n.opensWithItsOwnInterface,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class MachineFace extends StatelessWidget {
  const MachineFace({required this.pointer});
  final Offset pointer;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dx = ((pointer.dx - size.width / 2) / size.width).clamp(-.5, .5) * 18;
    final dy =
        ((pointer.dy - size.height / 3) / size.height).clamp(-.4, .4) * 12;
    return Center(
      child: Transform.translate(
        offset: Offset(dx, dy),
        child: Transform.rotate(
          angle: dx / 800,
          child: Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: ThemeChrome.paintsAtmosphere(context)
                  ? [
                      BoxShadow(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: .28),
                        blurRadius: 48,
                      ),
                    ]
                  : null,
            ),
            child: Image.asset(
              'assets/images/only_orb.webp',
              width: 168,
              height: 168,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating cards for the desktop workspace, on the root overlay so they
/// move over the library, the chat, the room desk and the rest of the window.
/// Empty space does not take taps. Only windows opened from the widget grid,
/// the library, or an agent are shown; the grid itself stays in the desk pane.
class DeskFloatLayer extends StatelessWidget {
  const DeskFloatLayer({
    required this.controller,
    required this.dependencies,
    required this.spaceId,
    required this.roomId,
  });

  final DeskController controller;
  final AppDependencies dependencies;
  final String spaceId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return ElpianMediaScope(
      resolver: ToolMedia.forSpace(dependencies.service, spaceId).call,
      child: PlaceAccent(ColorProps.desk, child: FloatingDesk(
        controller: controller,
        topInset: pad.top,
        bottomInset: pad.bottom,
        captureSurface: false,
        onlyPresented: true,
        showDock: false,
        windowContent: (context, window) => DeskSurfaceContent(
          dependencies: dependencies,
          spaceId: spaceId,
          roomId: roomId,
          window: window,
        ),
        pinPreview: (_) => const SizedBox.shrink(),
      )),
    );
  }
}

/// Hosts [DeskFloatLayer] on the root overlay for as long as this widget
/// is mounted (the desktop pane layout).
class DeskWindowPortal extends StatefulWidget {
  const DeskWindowPortal({required this.layer, required this.child});

  final Widget layer;
  final Widget child;

  @override
  State<DeskWindowPortal> createState() => _DeskWindowPortalState();
}

class _DeskWindowPortalState extends State<DeskWindowPortal> {
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _portal.show();
    });
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayLocation: OverlayChildLocation.rootOverlay,
      // A nested overlay so tooltips and menus inside a card do not
      // target the root theater. From inside this portal that walk
      // asserts node.depth > theater.depth and the page behind the
      // card becomes the red error screen.
      overlayChildBuilder: (context) => Overlay.wrap(child: widget.layer),
      child: widget.child,
    );
  }
}
