part of '../bridged_room_page.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _BridgedRoomPageBase extends ConsumerState<BridgedRoomPage> {
  final _input = TextEditingController();
  late final _drafts = ref.read(draftsProvider);

  final _chrome = RoomChatChrome();

  late final BridgedChatActions _actions = BridgedChatActions(
    repo: widget.repo,
    api: widget.api,
    chatId: widget.chatId,
    onError: (e) => say(_errorText(e)),
    onForwarded: (t) => say(context.l10n.forwardedTo(t)),
    onThreadStarted: _openThread,
  );

  // How the next send goes (set from the Send button's long-press menu, used once).
  bool _silentNext = false, _viewOnceNext = false, _videoNoteNext = false;

  int _scheduleNext = 0;

  AgentChatController? _agent;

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

  int _libraryTab = 1;

  final _shell = ChatShellController();

  /// The person's agents and the apps of the chat's twin room, once there is
  /// one. A chat that runs on the device is never seen by the node, so it
  /// cannot run a mention: the @ list stays empty there rather than let
  /// "@agent …" go to the network as plain text.
  ChatHelpers? _helpersIn(WidgetRef ref) {
    final a = _agent;
    if (a == null || !a.hasDesk || isLocalChat(widget.chatId)) return null;
    return ref.watch(chatHelpersProvider((space: a.spaceId, invited: true, agent: null))).value;
  }

  void _openThread(String id);
  BridgedChat? get _chat;
  Future<String> Function()? get _join;
  String get _platformName;
  Future<bool> _openHere(Uri u);
  String _errorText(Object e);
  Future<void> _openUrl(Uri u);
}
