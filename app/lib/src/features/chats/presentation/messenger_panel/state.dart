part of '../messenger_panel.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _ChatListBase extends ConsumerState<_ChatList> {
  final _search = TextEditingController();

  /// A bridged chat's summary, kept as long as the chat object itself is the same one.
  final Expando<ChatSummary> _summaries = Expando<ChatSummary>('bridged summary');

  ChatFilter _filter = ChatFilter.all;

  /// The messenger badge picked above the list (null: every chat).
  String? _network;

  /// The tab an address asked for, until there are chats to show on it.
  ({ChatFilter filter, String? network})? _asked;

  /// Spaces whose rooms are spread open inside the list.
  final _openSpaces = <String>{};

  bool _liveRetained = false;
  MessengerRepository? _messengers;

  int _lastRepoSig = 0;

  Timer? _repoTimer;

  bool _repoDirty = false;

  /// The search text the list is filtered by: [_search] a moment after typing stops.
  String _query = '';

  Timer? _queryTimer;

  /// Everything the list derives from its inputs (chats, filter, badge, search), computed once per
  /// change of those inputs instead of several times per build.
  Derived? _derived;

  Chats? _dChats;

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

  ChatSummary _summaryOf(BridgedChat c);

  /// Decillion's own chats.
  Chats get _chats => ref.read(chatsProvider);
  ChatsNotifier get _does => ref.read(chatsProvider.notifier);
  String get _me => ref.read(accountIdProvider);

  void _open(ChatSummary chat);
  void _toggleSpace(String spaceId);
  void _pick(ChatFilter filter, [String? network]);
  Future<void> _chatMenu(ChatSummary chat, {Offset? at, BuildContext? anchor});
  Derived get _d;
}
