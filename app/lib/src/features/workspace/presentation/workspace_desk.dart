import 'package:flutter/material.dart';
import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../elpian/core/media.dart' show ElpianMediaScope;
import '../../computer/presentation/preview_view.dart';
import '../../desk/domain/desk_models.dart';
import '../../desk/presentation/compact_desk.dart';
import '../../../shared/ui_kit/compact_summary.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk/presentation/desk_layout_switch.dart';
import '../../desk/presentation/desk_report_view.dart';
import '../../desk/presentation/floating_desk.dart';
import '../../desk/presentation/free_desk.dart';
import '../../../shared/elpian/frontend_presentation.dart';
import '../../files/presentation/file_viewer.dart';
import '../../conversation/presentation/widgets/shared_file_viewer.dart';
import '../../tools/data/tools_api.dart';
import '../../../domain/models/tool_models.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart';
import '../../tools/presentation/mcp_app_view.dart';
import '../../tools/presentation/tool_frontend_view.dart';
import '../../tools/presentation/runtime/tool_media.dart';
import 'workspace_wallpaper.dart';
import '../../computer/presentation/computer_session.dart';
import 'workspace_desk_windows.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/customization/props/color_props.dart';

/// The room's desk: tools' frontends as floating card windows (opened by
/// people from the library and by agents showing results) and the dock. An
/// empty desk shows the machine. On a phone the windows are a widget grid.
/// On the desktop room desk ([board]) they are that same grid, and opening
/// one floats a card over the whole screen. Elsewhere on a wide surface the
/// windows themselves are the floating cards. On that desktop, [underlay]
/// holds the left/right panels under the windows so cards can float over them.
class CenterDesk extends StatelessWidget {
  const CenterDesk({
    required this.workspace,
    required this.room,
    required this.pointer,
    required this.controller,
    required this.dependencies,
    required this.spaceId,
    required this.roomId,
    this.underlay,
    this.topContentInset = 0,
    this.board = false,
  });
  final String workspace;
  final String? room;
  final Offset pointer;
  final DeskController controller;
  final AppDependencies dependencies;
  final String spaceId;
  final String roomId;
  final Widget? underlay;
  final double topContentInset;

  /// Widget grid, as on a phone. Opening a widget floats its card.
  final bool board;

  Widget _frontend(String tool, ShownResult? shown) => ToolFrontendView(
    key: ValueKey('$tool/${shown?.microtool}/${shown?.args}'),
    api: ToolsApi.of(dependencies.service),
    botId: tool,
    spaceId: spaceId,
    roomId: roomId,
    userId: dependencies.sessionController.session?.accountId ?? '',
    shown: shown,
  );

  /// A window's frontend, whatever its kind; the enclosing
  /// [FrontendPresentation] says whether in full or as a compact widget.
  Widget _windowContent(BuildContext context, DeskWindow w) =>
      DeskSurfaceContent(
        dependencies: dependencies,
        spaceId: spaceId,
        roomId: roomId,
        window: w,
      );

  Widget _pinPreview(DeskPin p) => p.isAgui || p.isHtmlReport || p.isElpianReport
      ? DeskKindPreview(pin: p)
      : p.isWeb
      ? WebPinPreview(title: p.label)
      : p.isComputer
      ? const CompactSummaryView(
          summary: CompactSummary(
            title: 'Computer',
            caption: 'The project’s desktop',
            icon: 'computer',
          ),
        )
      : p.isFile
      ? FilePreview(path: p.fileId.isEmpty ? p.filePath : p.label)
      : p.isApp
      ? AppPinPreview(name: p.name)
      : _frontend(p.tool, p.shown);

  Widget _emptyState(
    BuildContext context, {
    required bool widgets,
    bool free = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 150, child: MachineFace(pointer: pointer)),
            const SizedBox(height: 8),
            Text(
              room == null ? context.l10n.myDesk : '$room desk',
              style: TextStyle(
                fontSize: AppText.heading,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                free
                    ? context.l10n.aFreeWhiteboardAppsOpenHere
                    : widgets
                    ? (board
                          ? context.l10n.data('Apps sit here as widgets. Open one and it floats over the workspace.')
                          : context.l10n.data('App results open here as widgets. Ask an agent, or open an app from the library.'))
                    : context.l10n.appResultsOpenHereAsWindows,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          if (ThemeChrome.paintsAtmosphere(context))
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: WorkspacePatternPainter(workspace),
                ),
              ),
            ),
          Positioned.fill(
            // Every window's images, videos and audio load from the space's
            // project files, stored files and the node, as this person.
            child: ElpianMediaScope(
              resolver: ToolMedia.forSpace(dependencies.service, spaceId).call,
              // Phones: the windows as compact widgets on a grid, each opened
              // in a bottom sheet, or (by the person's switch) the free
              // whiteboard; wider screens: floating card windows.
              child: ListenableBuilder(
                listenable: Listenable.merge([DeskBoardMode.listenable, controller]),
                builder: (context, _) => LayoutBuilder(
                  builder: (context, box) {
                    // A desk wider than a small tablet is a free whiteboard.
                    if (board && box.maxWidth >= freeDeskWidth) {
                      return FreeDesk(
                        controller: controller,
                        topInset: topContentInset,
                        windowContent: _windowContent,
                        pinPreview: _pinPreview,
                        emptyState: _emptyState(
                          context,
                          widgets: true,
                          free: true,
                        ),
                      );
                    }
                    // A narrower one is the widget grid, or the whiteboard
                    // if the person switched to it.
                    final narrow = DeskBoardMode.narrow(box.maxWidth);
                    // Only what is there is shown: just drawings is the whiteboard, just apps the grid, and the
                    // switch between them is offered once both exist.
                    final both = controller.hasDesk && controller.hasBoard;
                    final boardNow = both || !controller.hasContent ? DeskBoardMode.on : controller.hasBoard;
                    final switchLayout = narrow && both;
                    if (narrow && boardNow) {
                      return FreeDesk(
                        controller: controller,
                        topInset: topContentInset,
                        windowContent: _windowContent,
                        pinPreview: _pinPreview,
                        emptyState: _emptyState(
                          context,
                          widgets: true,
                          free: true,
                        ),
                        layoutSwitch: switchLayout ? const DeskLayoutSwitch(board: true) : null,
                      );
                    }
                    return board || narrow
                        ? CompactDesk(
                            controller: controller,
                            topInset: topContentInset,
                            floatOnOpen: board,
                            windowContent: _windowContent,
                            pinPreview: _pinPreview,
                            emptyState: _emptyState(context, widgets: true),
                            layoutSwitch: switchLayout
                                ? const DeskLayoutSwitch(board: false)
                                : null,
                          )
                        : PlaceAccent(ColorProps.desk, child: FloatingDesk(
                            controller: controller,
                            topInset: topContentInset,
                            underlay: underlay,
                            windowContent: _windowContent,
                            pinPreview: _pinPreview,
                            emptyState: _emptyState(context, widgets: false),
                          ));
                  },
                ),
              ),
            ),
          ),
        ],
      ),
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
