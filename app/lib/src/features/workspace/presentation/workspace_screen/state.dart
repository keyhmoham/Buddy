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

  late final WorkspaceController session;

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
  String get workspace;
  String? get room;
  int get libraryTab;
  int get mobilePage;
  List<Bot> get bots;
  List<Bot> get spaceBots;
  DeskController get deskController;
  List<String> get rooms;
  List<RoomMessage> get chatMessages;
  bool get chatHasMore;
  bool get chatLoadingOlder;
  Future<void> _leaveToFeed();
  Future<void> _connectApp(Bot bot, bool reconnect);
  Future<void> _addBotToWorkspace(Bot bot);
  Future<void> _addAppToWorkspace();
  Future<void> _removeBotFromWorkspace(Bot bot);
  Future<void> _sendRoomMessage( String body, List<String> mentions, List<String> attachments, { String replyTo = '', });
  Future<void> _editRoomMessage(RoomMessage m, String body);
  Future<void> _deleteRoomMessage(RoomMessage m);
  Future<void> _reportRoomMessage(RoomMessage m);
  Future<void> _createRoom();
  void openApp(Bot bot);
  void _openFile(String path);
  void openRoom(String value);
  void _openSpaceFeed();
  void goHome();
  Future<void> switchWorkspace(String value, {String spaceId = ''});
  void _search(BuildContext context);
  Future<void> _openSpaceProfile();
}
