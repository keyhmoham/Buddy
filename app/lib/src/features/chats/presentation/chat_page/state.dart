part of '../chat_page.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _ChatPageBase extends State<ChatPage> {
  late final TextEditingController? _draft = widget.initialDraft.isEmpty
      ? null
      : TextEditingController(text: widget.initialDraft);

  RoomChatPage _page = const RoomChatPage();

  List<Bot> _agents = const [];

  List<Bot> _apps = const [];

  Timer? _poll;

  bool _loading = false;

  /// A refresh was asked for while one was running: the running one may have
  /// read the chat before what just changed (a message sent, an answer
  /// started), so it runs again as soon as that one ends.
  bool _reloadAfter = false;

  /// Polling ticks every second; an idle chat loads on every third tick.
  int _tick = 0;

  /// After sending, the chat is polled every second until then, so an answer
  /// that starts (the "thinking" bubble) and ends quickly is still seen.
  DateTime _fastUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// True until the first fetch of this chat finishes (success or failure).
  bool _initialLoading = true;

  bool _loadingOlder = false;

  DateTime? _seen;

  late ChatSummary _chat = widget.chat;

  /// The open thread of the chat's room; null for its main thread.
  RoomThread? _thread;

  late final DeskController _desk = DeskController(
    DeskApi.of(widget.dependencies.service),
  );

  /// 0 = Desk, 1 = Chat (same order as space mobile tabs).
  int _surface = 1;

  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Library rail selection. Agents, matching the first direct-chat tab.
  int _libraryTab = 1;

  List<Bot> _allBots = const [];

  Map<String, ({String auth, bool connected, String name})> _connections =
      const {};

  /// Desktop: the desk is a pane beside the chat, so the Desk/Chat tabs hide.
  bool _deskBeside = false;

  /// The desktop library card is open over the chat.
  bool _libraryOpen = false;

  /// Work and Routines for the collapsing header, filled by [RoomChat].
  final _roomChrome = RoomChatChrome();

  LiveVoiceController? _voice;

  /// The desk has something on it (an app's window, a pin, a drawing). Until then a chat is only the chat: no Desk tab,
  /// no desk pane. They appear as soon as the desk's own poll sees the first thing, and go when the last one is removed.
  bool _hasDesk = false;

  /// The chat keeps its state (scroll, draft) when the desk appears and it moves into a split pane or a tab.
  final _chatKey = GlobalKey(debugLabel: 'direct-chat-body');

  ChatSummary get chat;
  String get _roomId;
  BuddyService get _service;
  bool get _isAiChat;
  bool get _showDualTabs;
  void _hideDesk();
  void _hint(String text);
  String get _peerId;
  Future<void> _loadAgents();
  bool _mentionsAssistant(String body, List<String> mentions);
  List<String> _otherMentionedAgentIds(List<String> mentions, String body);
  String get _assistantBotId;
  Future<void> _togglePin();
  Future<void> _clear();
  Future<void> _toggleBlock();
  void _selectSurface(int value);
  bool _isPeerAgent(Bot bot);
}
