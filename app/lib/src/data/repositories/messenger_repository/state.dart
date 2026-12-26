part of '../messenger_repository.dart';

/// What the parts of the repository share: what is held for the account, and
/// the steps one part takes for another.
abstract class _MessengerBase extends ChangeNotifier {
  _MessengerBase(
    this.api, {
    this.pollEvery = const Duration(seconds: 4),
    this.messagePollEvery = const Duration(milliseconds: 2500),
    this.syncEvery = const Duration(seconds: 3),
    this.syncTries = 60,
    this.typingTimeout = const Duration(seconds: 12),
  });

  final MessengerApi api;

  final Duration pollEvery;

  final Duration messagePollEvery;

  /// How often a network whose chats are still arriving is asked again, and how many times.
  final Duration syncEvery;

  final int syncTries;

  /// null until the server has been asked; false when it has no gateway (the
  /// messenger features then do not appear at all).
  bool? available;

  /// The networks the node runs (cloud mode).
  List<MessengerPlatform> platforms = const [];

  /// The networks that run on this device (local mode), with their accounts.
  List<MessengerPlatform> devicePlatforms = const [];

  List<BridgedChat> chats = const [];

  String? error;

  bool loadingChats = false;

  /// Where each network's chat list stands (its chats, and whether more are arriving).
  final Map<String, PlatformSync> syncState = {};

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

  StreamSubscription<GatewayEvent>? _live;

  Timer? _chatPoll;

  Timer? _messagePoll;

  Timer? _retry;

  int _failures = 0;

  bool _liveOn = false;

  bool _disposed = false;

  bool _chatsFresh = false;

  ChatSyncPlugins? _plugins;

  final Set<String> _syncRunning = {};

  final Set<String> _synced = {};

  /// Chats the person left or the network removed: a later read that lacks them is believed.
  final Set<String> _gone = {};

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

  bool? _liveSubscribed;

  /// Starts following changes: the gateway's event stream where the platform
  /// can read one, otherwise a gentle poll.
  int _liveUsers = 0;

  Future<void> refreshPlatforms();
  List<BridgedChat> _reconcile(List<BridgedChat> fresh);
  Future<void> refreshChats();
  BridgedChat? chat(String id);
  Future<void> loadChatInfo(String chatId);
  List<BridgedMessage> _withOverlays(String chatId, List<BridgedMessage> real);
  Future<T> _optimisticChat<T>(String chatId, BridgedChat Function(BridgedChat) apply, BridgedChat Function(BridgedChat) undo, Future<T> Function() call);
  void _settleEchoes(String chatId);
  Future<void> openChat(String chatId);
  void startLive();
  void stopLive();
  Future<void> _syncMessages(String chatId);
  void _noteInList(BridgedMessage m, {required bool isNew});
  void _notify();
}
