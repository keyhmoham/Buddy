part of '../workspace_screen.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _WorkspaceScreenBase extends ConsumerState<WorkspaceScreen>
    with SingleTickerProviderStateMixin {
  final scaffoldKey = GlobalKey<ScaffoldState>();

  final mobilePages = PageController();

  /// Work, Routines and Threads of the open room, filled by its [RoomChat];
  /// the header's menu opens them.
  final _chrome = RoomChatChrome();

  bool _libraryOpen = false;

  /// The room's desk has something on it (an app, a pin, a drawing) and was not put away by hand. Until then the room
  /// is its chat (or feed) alone: no Desk tab, no desk pane.
  bool _hasDesk = false;

  final _chatKeys = <String, GlobalKey>{};

  /// The space on the page, and what the person can do with it.
  late final _provider = workspaceProvider((
    name: widget.initialWorkspace,
    spaceId: widget.initialSpaceId ?? '',
    room: widget.initialRoom ?? '',
    roomId: widget.initialRoomId ?? '',
  ));
  OpenWorkspace get _open => ref.read(_provider);
  WorkspaceNotifier get _does => ref.read(_provider.notifier);

  /// The desk of the room on screen (the space's own on the feed).
  late final deskController = DeskController(
    DeskApi.of(ref.read(buddyServiceProvider)),
    live: ref.read(liveProvider),
  );

  int _libraryTab = 0;

  /// The workspace file opened last, highlighted in the Files tab.
  String _openFilePath = '';

  /// The phone's page: the desk or the conversation.
  int _mobilePage = 0;

  Offset pointer = Offset.zero;

  // Starts away: the workspace arrives the way a switched-to one does.
  late final AnimationController workspaceMotion = workspaceMotionController(
    this,
    value: 0,
  );

  /// The phone header of an open room: the same floating pill a direct chat
  /// has, with the space's avatar and name (the room and thread beneath), a
  /// back arrow and the menu.
  final _members = <String, int>{};

  GlobalKey _chatKeyFor(String kind);
  String get _deskKey;
  bool get _compact;
  Future<void> _leaveToFeed();
  Future<void> _connectApp(Bot bot, bool reconnect);
  Future<void> _addBotToWorkspace(Bot bot);
  Future<void> _addAppToWorkspace();
  Future<void> _removeBotFromWorkspace(Bot bot);
  Future<void> _tell(Future<void> Function() run, String Function(Object error) say);
  Future<void> _createRoom();
  void openApp(Bot bot);
  void _openFile(String path);
  void _openSpaceFeed();
  Future<void> switchWorkspace(String value, {String spaceId = ''});
  void _search(BuildContext context);
  Future<void> _openSpaceProfile();
}
