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
import '../../tools/data/tools_api.dart';
import '../../../shared/elpian/frontend_presentation.dart';
import '../../conversation/presentation/widgets/shared_file_viewer.dart';
import '../../computer/presentation/preview_view.dart';
import '../../computer/presentation/computer_session.dart';
import '../../../domain/models/tool_models.dart';
import '../../files/presentation/file_viewer.dart';
import '../../tools/presentation/tool_frontend_view.dart';
import '../../tools/presentation/mcp_app_view.dart';
import '../../desk/presentation/desk_report_view.dart';
import '../../desk/domain/desk_models.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart';
import '../../../shared/ui_kit/compact_summary.dart';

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

/// A desk window's frontend, in full or as the compact widget the enclosing
/// [FrontendPresentation] asks for. Shared by a room desk and the feed canvas.
class DeskSurfaceContent extends StatelessWidget {
  const DeskSurfaceContent({
    super.key,
    required this.dependencies,
    required this.spaceId,
    required this.roomId,
    required this.window,
  });

  final AppDependencies dependencies;
  final String spaceId;
  final String roomId;
  final DeskWindow window;

  Widget _frontend(String tool, ShownResult? shown) => ToolFrontendView(
    key: ValueKey('$tool/${shown?.microtool}/${shown?.args}'),
    api: ToolsApi.of(dependencies.service),
    botId: tool,
    spaceId: spaceId,
    roomId: roomId,
    userId: dependencies.sessionController.session?.accountId ?? '',
    shown: shown,
  );

  /// A web page window: the page itself, or, as a phone-board widget, a
  /// summary that opens it. An Elpian app ([elpian], its program) runs
  /// natively instead of as a web page.
  Widget _page(
    BuildContext context,
    String id,
    String page,
    String title, {
    String elpian = '',
    String widget = '',
  }) => FrontendPresentation.isCompact(context)
      ? (widget.isEmpty
            ? CompactSummaryView(
                summary: CompactSummary(
                  title: title.isEmpty ? 'Web page' : title,
                  caption: 'Tap to open',
                  icon: 'language',
                ),
              )
            : LivePreview(
                key: ValueKey('widget-$id-$page-$widget'),
                service: dependencies.service,
                spaceId: spaceId,
                title: title,
                page: page,
                compact: true,
                content: (_) => IgnorePointer(
                  child: ElpianAppView(
                    key: ValueKey('elpian-widget-$id-$page-$widget'),
                    service: dependencies.service,
                    page: page,
                    entry: widget,
                    spaceId: spaceId,
                    roomId: roomId,
                    title: title,
                  ),
                ),
              ))
      : LivePreview(
          key: ValueKey('web-$id-$page-$elpian'),
          service: dependencies.service,
          spaceId: spaceId,
          title: title,
          page: page,
          content: elpian.isEmpty
              ? null
              : (_) => ElpianAppView(
                  key: ValueKey('elpian-$id-$page-$elpian'),
                  service: dependencies.service,
                  page: page,
                  entry: elpian,
                  spaceId: spaceId,
                  roomId: roomId,
                  title: title,
                ),
        );

  @override
  Widget build(BuildContext context) {
    final w = window;
    return w.isAgui
        ? DeskAgUiView(window: w)
        : w.isHtmlReport || w.isElpianReport
        ? DeskReportView(
            service: dependencies.service,
            window: w,
            spaceId: spaceId,
            roomId: roomId,
          )
        : w.isWeb
        ? _page(
            context,
            w.id,
            w.page,
            w.label,
            elpian: w.elpian,
            widget: w.widget,
          )
        : w.isComputer
        ? (FrontendPresentation.isCompact(context)
              ? CompactSummaryView(
                  summary: CompactSummary(
                    title: context.l10n.computer,
                    caption: context.l10n.tapToOpen2,
                    icon: 'computer',
                  ),
                )
              : ComputerSession(
                  key: ValueKey('computer-${w.id}'),
                  service: dependencies.service,
                  spaceId: spaceId,
                ))
        : w.isFile
        ? (FrontendPresentation.isCompact(context)
              ? FilePreview(path: w.fileId.isEmpty ? w.filePath : w.label)
              : w.fileId.isNotEmpty
              ? SharedFileWindow(
                  key: ValueKey('shared-${w.id}-${w.fileId}'),
                  service: dependencies.service,
                  fileId: w.fileId,
                )
              : WorkspaceFileViewer(
                  key: ValueKey('file-${w.id}-${w.filePath}'),
                  service: dependencies.service,
                  spaceId: spaceId,
                  path: w.filePath,
                  showHeader: false,
                ))
        : w.isApp
        ? (FrontendPresentation.isCompact(context)
              ? CompactSummaryView(
                  summary: CompactSummary(
                    title: w.microtool.isEmpty ? w.name : w.microtool,
                    caption: w.argsSummary,
                    icon: 'apps',
                  ),
                )
              : McpAppView(
                  key: ValueKey('app-${w.id}'),
                  api: ToolsApi.of(dependencies.service),
                  botId: w.tool,
                  spaceId: spaceId,
                  roomId: roomId,
                  microtool: w.microtool,
                  args: w.args,
                ))
        : _frontend(w.tool, w.shown);
  }
}
