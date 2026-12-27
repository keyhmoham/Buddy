part of '../bridged_room_page.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _BridgedRoomPageBase extends ConsumerState<BridgedRoomPage> {
  final _input = TextEditingController();

  final _chrome = RoomChatChrome();

  late final BridgedChatActions _actions = BridgedChatActions(repo: widget.repo, api: widget.api, chatId: widget.chatId, onError: (e) => _snack(_errorText(e)), onForwarded: (t) => _snack(context.l10n.forwardedTo(t)), onThreadStarted: _openThread);

  // How the next send goes (set from the Send button's long-press menu, used once).
  bool _silentNext = false, _viewOnceNext = false, _videoNoteNext = false;

  int _scheduleNext = 0;

  AgentChatController? _agent;

  List<Bot> _mentionable = const [];

  String _botsFor = '';

  late final int _unreadAtOpen;

  String _lastSeen = '';

  bool _prefetching = false;

  String _pressing = '';

  bool _joining = false;

  BridgedPresence? _presence;

  /// Opens links to other chats and people of a messenger, as Explore does. Made with the first such link.
  NetworkSearch? _links;

  /// What the network's plugins add to the attach menu, asked once when the chat opens.
  List<ComposerEntry> _entries = const [];

  List<Bot> _apps = const [];

  List<Bot> _allBots = const [];

  Map<String, ({String auth, bool connected, String name})> _connections = const {};

  int _libraryTab = 1;

  final _shell = ChatShellController();

  void _openThread(String id);
  BridgedChat? get _chat;
  Future<String> Function()? get _join;
  String get _platformName;
  Future<bool> _openHere(Uri u);
  Future<void> _loadMentionable(String spaceId);
  void _snack(String text);
  String _errorText(Object e);
  Future<void> _openUrl(Uri u);
  Future<void> _loadLibrary(String spaceId);
}
