part of '../messenger_repository.dart';

/// What the parts of the repository share: what is held for the account, and
/// the steps one part takes for another.
abstract class _MessengerBase extends ChangeNotifier {
  _MessengerBase(
    this.api, {
    this.syncEvery = const Duration(seconds: 15),
    this.syncTries = 12,
    this.typingTimeout = const Duration(seconds: 12),
    this.onRead,
  });

  final MessengerApi api;

  /// Told how far others have read chats, by chat, whenever the node says so (`readMarksProvider` keeps it for the ticks).
  final void Function(Map<String, int> marks)? onRead;

  /// How often a network whose chats are still arriving is asked again while the feed says nothing of it, and how many times.
  final Duration syncEvery;

  final int syncTries;

  /// null until the server has been asked; false when it has no gateway (the
  /// messenger features then do not appear at all).
  bool? available;

  /// The networks the node runs (cloud mode).
  List<MessengerPlatform> platforms = const [];

  /// The networks that run on this device (local mode), with their accounts.
  List<MessengerPlatform> devicePlatforms = const [];

  /// The chats as they are shown: what the node has ([_known]) with what the person asked for and is sending on top, in the
  /// order of the list. Only [_showChats] makes it.
  List<BridgedChat> chats = const [];

  /// The chats as the node has them. Nothing of the person's shows here before the node took it.
  List<BridgedChat> _known = const [];

  /// When a chat's copy was last brought up to date by itself: an event about it, or something the node agreed to. A list
  /// that was asked for before that says less than the copy does.
  final Map<String, DateTime> _heard = {};

  /// What the person asked for and the node has not agreed to yet: when each chat was pinned (ms, 0 to let it go), whether
  /// it is muted, that it is read, and its timer.
  late final _pins = Wanted<String, int>(_chatsChanged);
  late final _mutes = Wanted<String, bool>(_chatsChanged);
  late final _reads = Wanted<String, _Read>(_chatsChanged);
  late final _timers = Wanted<String, int>(_chatsChanged);

  String? error;

  bool loadingChats = false;

  /// Where each network's chat list stands (its chats, and whether more are arriving).
  final Map<String, PlatformSync> syncState = {};

  /// The networks whose chats are awaited.
  final Map<String, Completer<void>> _settled = {};

  final Map<String, List<BridgedMessage>> _messages = {};

  final Map<String, String> _older = {};

  final Map<String, List<String>> _typing = {};

  final Map<String, Timer> _typingEnds = {};

  /// What a chat with a bot offers (commands, menu app), read once per chat. A null value says the chat is no bot's.
  final Map<String, BotInfo?> _bots = {};

  final Set<String> _botAsked = {};

  /// How long "typing" stands without a fresh sign from the node. The node says it again every few seconds while
  /// the person types and says "stopped" when they stop; this only ends a line whose "stopped" never arrived
  /// (a dropped event, a node that predates it), so a chat never says someone types for good.
  final Duration typingTimeout;

  final Set<String> _atStart = {};

  String? _watching;

  // ignore: cancel_subscriptions, stopLive (live.dart) does it
  StreamSubscription<GatewayEvent>? _live;

  Timer? _retry;

  int _failures = 0;

  bool _liveOn = false;

  bool _disposed = false;

  bool _chatsFresh = false;

  ChatSyncPlugins? _plugins;

  final Set<String> _syncRunning = {};

  final Set<String> _synced = {};

  /// Chats the person left, deleted or the network removed, and when. A list asked for later that has one brings it back:
  /// someone wrote there again.
  final Map<String, DateTime> _gone = {};

  Future<void>? _chatsRead;

  bool _chatsAgain = false;

  DateTime? _platformsAt;

  /// Chats opened from a search that are not in the list: a public channel being looked at ([Visit.join] set), or one of
  /// the person's own the list has not brought. They never join [chats], and are forgotten when the page closes.
  final Map<String, Visit> _visited = {};

  /// A message the person just sent that the network has not confirmed yet: it is drawn at once (the way a direct chat
  /// does) and replaced by the real one. [confirmedId] is the id the node answered with.
  final Map<String, List<_Echo>> _echoes = {};

  int _echoN = 0;

  /// Changes to messages the person asked for and the network has not confirmed: a reaction, a delete, a pin, a vote, an edit.
  /// They are drawn over the node's copy at once. One is dropped (the message goes back to how it was) when the network
  /// refuses, and kept a few seconds after it agrees, so a read that was made before the network applied the change does not
  /// flicker the message back.
  final Map<String, List<_Overlay>> _overlays = {};

  /// The chats whose newest page has been answered at least once (with messages, or with none), and why the last ask failed.
  /// A chat with nothing to show is loading only until then: an empty answer is an answer, and a failed one can be retried.
  final Set<String> _opened = {};

  final Map<String, String> _openErrors = {};

  /// The message a chat should show when it opens, left by whoever opens it (a search answer).
  final Map<String, BridgedMessage> _goTo = {};

  final Map<String, (DateTime, ReactionChoices)> _reactionChoices = {};

  /// How many screens follow changes.
  int _liveUsers = 0;

  Future<void> refreshPlatforms();
  Future<void> refreshChats();
  BridgedChat? chat(String id);
  Future<void> loadChatInfo(String chatId);
  List<BridgedMessage> _withOverlays(String chatId, List<BridgedMessage> real);
  void _take(List<BridgedChat> fresh, DateTime asked);
  void _drop(String chatId);
  void _showChats();
  void visit(Visit v);
  void _change(String chatId, BridgedChat Function(BridgedChat known) change);
  void _settleEchoes(String chatId);
  Future<T> _optimistic<T>(
    String chatId,
    List<(String, BridgedMessage Function(BridgedMessage))> edits,
    Future<T> Function() call,
  );
  void _deleted(String chatId, String id);
  BridgedMessage? _lastShown(BridgedChat c);
  List<BridgedMessage> messagesOf(String chatId);
  void _showNewestInList(String chatId);
  Future<void> openChat(String chatId);
  void startLive();
  void stopLive();
  Future<void> _syncMessages(String chatId);
  void _noteInList(BridgedMessage m, {required bool isNew});
  void _notify();

  void _chatsChanged() {
    _showChats();
    _notify();
  }
}
