part of '../messenger_panel.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _ChatListBase extends State<_ChatList> {
  final _search = TextEditingController();

  /// Decillion's own chats and projects.
  List<ChatSummary> _native = const [];

  /// A bridged chat's summary, kept as long as the chat object itself is the same one.
  final Expando<ChatSummary> _summaries = Expando<ChatSummary>(
    'bridged summary',
  );

  /// Owned agents keyed by bot id and account id, so a chat row uses the same
  /// face as the open conversation instead of a look seeded from the account.
  Map<String, Bot> _agents = const {};

  int _requests = 0;

  bool _loading = true;

  String? _error;

  ChatFilter _filter = ChatFilter.all;

  /// The messenger badge picked above the list (null: every chat).
  String? _network;

  Timer? _poll;

  bool _refreshing = false;

  /// Spaces whose rooms are spread open inside the list.
  final _openSpaces = <String>{};

  bool _liveRetained = false;

  int _nativeSig = 0;

  /// Bumped whenever [_native] or [_agents] is replaced.
  int _nativeGen = 0;

  int _lastRepoSig = 0;

  Timer? _repoTimer;

  bool _repoDirty = false;

  /// The search text the list is filtered by: [_search] a moment after typing stops.
  String _query = '';

  Timer? _queryTimer;

  /// A read that is asked for while another is running (a pin or mute just made) runs once more after it, so the change
  /// is never left waiting for the next poll.
  bool _loadAgain = false;

  /// Everything the list derives from its inputs (chats, filter, badge, search), computed once per
  /// change of those inputs instead of several times per build.
  Derived? _derived;

  int _dNative = -1;

  List<BridgedChat>? _dBridged;

  bool _dAccounts = false;

  int _dConnected = 0;

  ChatFilter? _dFilter;

  String? _dNetwork;

  String _dQuery = '';

  /// The lower-cased text a search looks in, built once per chat object.
  final Expando<String> _haystacks = Expando<String>('chat search text');

  /// Built rows, kept while what they show is unchanged: a rebuild of the list hands the same
  /// widget instance back, and Flutter then skips that row entirely.
  final _rows = <String, ({Object sig, Widget widget})>{};

  /// How many rows a glass-pack card holds so far.
  int _glassWindow = 60;

  ChatSummary _summaryOf(BridgedChat c);
  BuddyService get _service;
  String get _me;
  Bot? _agentFor(ChatSummary chat);
  Future<void> _load({bool force = false});
  Future<void> _open(ChatSummary chat);
  void _toggleSpace(String spaceId);
  Future<void> _chatMenu( ChatSummary chat, { Offset? at, BuildContext? anchor, });
  Derived get _d;
}
