import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/props/layout_props.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/layout/split_pane.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/notifications_menu.dart';
import '../../messengers/presentation/bridged_chat_view.dart';
import '../../workspace/presentation/workspace_entry.dart' as workspace_entry;
import 'chat_page.dart';
import 'messenger_panel.dart';

/// Full-page chat destination for the desktop shell.
///
/// List–detail: the conversation list is a fixed pane and the open thread
/// fills the rest. Selecting a chat stays on this page.
class ChatsPage extends StatefulWidget {
  const ChatsPage({
    super.key,
    required this.dependencies,
    this.onOpenSpaceRoom,
    this.onOpenWorkspace,
    this.assistantAsks,
  });

  final AppDependencies dependencies;

  /// Opens a room on the workspace page (desk, chat, and the rest).
  final void Function(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  )?
  onOpenSpaceRoom;

  /// Opens a newly created workspace.
  final ValueChanged<String>? onOpenWorkspace;

  /// Rings when the rail's assistant button is pressed.
  final Listenable? assistantAsks;

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  ChatSummary? _selected;

  /// A space opened from this list, shown beside it like a direct chat.
  ({String spaceId, String spaceName, String roomName, String roomId})? _space;

  bool _split = false;

  @override
  void initState() {
    super.initState();
    widget.assistantAsks?.addListener(_onAssistantAsked);
  }

  @override
  void dispose() {
    widget.assistantAsks?.removeListener(_onAssistantAsked);
    super.dispose();
  }

  /// The assistant opens beside the list, or over it where there is no room.
  Future<void> _onAssistantAsked() async {
    final chat = await openAssistantChat(context, widget.dependencies);
    if (!mounted || chat == null) return;
    if (!_split) return showChat(context, widget.dependencies, chat);
    setState(() {
      _space = null;
      _selected = chat;
    });
  }

  void _openHere(
    String spaceId,
    String spaceName,
    String roomName,
    String roomId,
  ) {
    setState(() {
      _selected = null;
      _space = (
        spaceId: spaceId,
        spaceName: spaceName,
        roomName: roomName,
        roomId: roomId,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final split =
        !AppHeightClass.fromHeight(size.height).isCompact && size.width >= 720;
    _split = split;
    final list = MessengerPanel(
      bell: NotificationsBell(
        dependencies: widget.dependencies,
        onOpenSpace: widget.onOpenWorkspace,
      ),
      dependencies: widget.dependencies,
      embedded: true,
      onOpenSpaceRoom: split && widget.onOpenSpaceRoom != null
          ? _openHere
          : widget.onOpenSpaceRoom,
      onOpenWorkspace: widget.onOpenWorkspace,
      onSelect: split
          ? (chat) {
              // A messenger chat is not a project room, whatever server it belongs to.
              if (!chat.direct && !chat.isBridged && widget.onOpenSpaceRoom != null) {
                _openHere(
                  chat.spaceId,
                  chat.spaceName,
                  chat.roomName,
                  chat.roomId,
                );
                return;
              }
              setState(() {
                _space = null;
                _selected = chat;
              });
            }
          : null,
    );
    final space = _space;
    final detail = space != null
        ? workspace_entry.deferredWorkspaceScreen(
            key: ValueKey('${space.spaceId}/${space.roomId}'),
            dependencies: widget.dependencies,
            initialWorkspace: space.spaceName,
            initialSpaceId: space.spaceId,
            initialRoom: space.roomName,
            initialRoomId: space.roomId,
            desktopShell: true,
          )
        : _selected == null
        ? const _ChatPlaceholder()
        : _selected!.isBridged
        ? PlaceAccent(ColorProps.chat, child: BridgedChatView(
            key: ValueKey('${_selected!.spaceId}/${_selected!.roomId}'),
            dependencies: widget.dependencies,
            chat: _selected!,
            embedded: true,
          ))
        : PlaceAccent(ColorProps.chat, child: ChatPage(
            key: ValueKey('${_selected!.spaceId}/${_selected!.roomId}'),
            dependencies: widget.dependencies,
            chat: _selected!,
            embedded: true,
          ));
    return ColoredBox(
      color: context.surfaceColor(SurfaceRole.page),
      // The list's width is the person's to drag, and the list can be put
      // away so the open chat (or room) takes the whole page.
      child: split
          ? SplitPane(
              storageKey: 'chats.list',
              sideLabel: context.l10n.chatsList,
              sideLeading: true,
              collapsible: true,
              minSideWidth: 240,
              minMainWidth: AppLayout.flexiblePaneMin,
              defaultSideWidth: (total) => AppLayout.paneWidths(
                innerWidth: total,
                leading: true,
                trailing: false,
                list: context.style(LayoutProps.listWidth),
              ).leading,
              side: AppPane(child: list),
              main: AppPane(child: detail),
            )
          : list,
    );
  }
}

class _ChatPlaceholder extends StatelessWidget {
  const _ChatPlaceholder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            AppIcons.messagesSquare,
            size: context.iconSize(36),
            color: scheme.onSurfaceVariant,
          ),
          SizedBox(height: context.space(12)),
          Text(
            context.l10n.selectAChat,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
