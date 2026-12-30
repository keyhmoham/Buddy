import 'dart:async';
import 'dart:typed_data';

import 'package:tooti/src/data/repositories/agent_overlay_repository.dart';
import 'package:tooti/src/data/services/bale_pay_gateway.dart';
import 'package:tooti/src/data/services/messenger_api.dart';
import 'package:tooti/src/domain/models/bale_pay.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/domain/models/reaction_choices.dart';
import 'package:tooti/src/domain/models/receipt.dart';

BridgedMessage msg(
  String id,
  String text, {
  int ts = 1,
  bool me = false,
  String chat = 'chat1',
  String name = 'Dana',
  String kind = 'text',
  bool redacted = false,
  BridgedMedia? media,
}) => BridgedMessage(
  id: id,
  chatId: chat,
  sender: BridgedSender(id: me ? '@me' : '@dana', name: me ? 'Me' : name, me: me),
  kind: kind,
  body: text,
  ts: ts,
  redacted: redacted,
  media: media,
);

BridgedChat chatOf({
  String id = 'chat1',
  String platform = 'telegram',
  String title = 'Dana',
  bool access = false,
  BridgedCaps caps = const BridgedCaps(reply: true, edit: true, reaction: true),
  int activity = 1,
  BridgedMessage? last,
}) => BridgedChat(
  id: id,
  platform: platform,
  title: title,
  kind: 'dm',
  caps: caps,
  agentAccess: access,
  activityAt: activity,
  last: last,
);

/// A gateway that records what was asked of it. `send` is the one door to a
/// network, so tests count calls to it.
class FakeMessengerApi implements MessengerApi {
  bool isAvailable = true;
  List<MessengerPlatform> platformList = [];
  List<BridgedChat> chatList = [];
  Map<String, List<BridgedMessage>> messages = {};
  final sent = <({String chat, String text, String replyTo, String editOf})>[];
  final accessCalls = <({String chat, bool allow})>[];
  final loginCalls = <String>[];
  final cancelled = <String>[];
  final loggedOut = <String>[];
  final reactions = <String>[];
  final deleted = <String>[];
  final _events = StreamController<GatewayEvent>.broadcast();
  bool failSend = false;

  /// How far others have read the chats, who has read a message, and what was asked of the latter.
  int readMark = 0;
  MessageReaders readers = const MessageReaders([]);
  final readersAsked = <String>[];

  @override
  Future<MessageReaders> messageReaders(BridgedMessage message) async {
    readersAsked.add(message.id);
    return readers;
  }

  /// When set, reading a chat's messages is refused with these words.
  String? historyError;

  /// When set, reading a chat's messages waits for it.
  Future<void>? historyGate;

  /// When set, `send` waits for it before answering (a slow network).
  Future<void>? sendGate;

  /// Steps handed out by startLogin / loginStep, in order.
  final List<Object> steps = [];

  /// When the script is empty a call waits here (a bridge holding a QR login open).
  final Completer<LoginStep> hold = Completer<LoginStep>();

  void emit(GatewayEvent e) => _events.add(e);

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<List<MessengerPlatform>> platforms() async => platformList;

  @override
  Future<LoginStep> startLogin(String platform, String flow, {bool local = false}) async {
    loginCalls.add('start:$platform:$flow');
    return _next();
  }

  @override
  Future<LoginStep> loginStep(
    String process,
    String stepId,
    String type,
    Map<String, dynamic> data, {
    String paste = '',
    String browser = '',
  }) async {
    loginCalls.add(
      'step:$stepId:$type:${data.entries.map((e) => '${e.key}=${e.value}').join(',')}${paste.isEmpty ? '' : 'paste=$paste'}${browser.isEmpty ? '' : 'browser=$browser'}',
    );
    return _next();
  }

  Future<LoginStep> _next() async {
    if (steps.isEmpty) return hold.future;
    final s = steps.removeAt(0);
    if (s is GatewayException) throw s;
    return s as LoginStep;
  }

  @override
  Future<BrowserSession> browserStart(String process, {required int width, required int height}) async =>
      const BrowserSession(
        session: 's',
        url: 'wss://node.test/b',
        status: BrowserStatus(state: 'waiting'),
      );

  @override
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted}) async {
    chatList = [for (final x in chatList) x.id == chatId ? x.copyWith(pinned: pinned, muted: muted) : x];
  }

  /// What the next clear answers; null makes it a clear only the app's view carries.
  ChatClearResult? clearAnswer;
  final List<String> cleared = [];

  @override
  Future<ChatClearResult> clearChat(String chatId) async {
    cleared.add(chatId);
    return clearAnswer ?? ChatClearResult(chat: chatList.firstWhere((c) => c.id == chatId));
  }

  @override
  Future<void> cancelLogin(String process) async => cancelled.add(process);

  @override
  Future<void> logout(String platform, String loginId) async => loggedOut.add('$platform:$loginId');

  final agentsOutside = <String>[];

  @override
  Future<void> setAgentsOutside(String platform, String loginId, {required bool on}) async =>
      agentsOutside.add('$platform:$loginId:$on');

  /// What each network's sync answers, in order (the last one repeats); empty: settled with the chats it has.
  final Map<String, List<PlatformSync>> syncScript = {};
  final syncCalls = <String>[];
  final syncFails = <String>{};

  @override
  Future<PlatformSync> syncPlatform(String platform) async {
    syncCalls.add(platform);
    if (syncFails.contains(platform)) {
      throw const GatewayException('bridge_down', 'the bridge did not answer', status: 502);
    }
    final script = syncScript[platform];
    if (script == null || script.isEmpty) {
      return PlatformSync(platform: platform, chats: chatList.where((c) => c.platform == platform).length);
    }
    return script.length > 1 ? script.removeAt(0) : script.first;
  }

  Future<void> Function()? onChats;
  @override
  Future<List<BridgedChat>> chats() async {
    await onChats?.call();
    return chatList;
  }

  LibraryPage libraryPage = const LibraryPage();

  /// Pages by kind, for a test that wants kinds to differ; a kind not in it gets [libraryPage].
  final Map<String, LibraryPage> libraryByKind = {};
  final List<String> libraryAsked = [];
  final List<int> libraryLimits = [];

  /// How many of the next library calls fail first (a busy network).
  int libraryFailures = 0;
  @override
  Future<LibraryPage> library(String chatId, {String kind = 'all', String before = '', int limit = 60}) async {
    libraryAsked.add(kind);
    libraryLimits.add(limit);
    if (libraryFailures > 0) {
      libraryFailures--;
      throw const GatewayException('timeout', 'The network is busy');
    }
    return libraryByKind[kind] ?? libraryPage;
  }

  @override
  Future<HistoryPage> history(String chatId, {String before = '', int limit = 40}) async {
    await historyGate;
    final refused = historyError;
    if (refused != null) throw GatewayException('UNAVAILABLE', refused);
    return (messages: messages[chatId] ?? const <BridgedMessage>[], next: '', readMark: readMark);
  }

  @override
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    String txn = '',
    bool silent = false,
    int scheduleAt = 0,
  }) async {
    if (silent || scheduleAt > 0) sendOptions.add('${silent ? 'silent' : ''}${scheduleAt > 0 ? 'at$scheduleAt' : ''}');
    await sendGate;
    if (failSend) {
      throw const GatewayException('too_large', 'That message is longer than this network allows.', status: 413);
    }
    sent.add((chat: chatId, text: text, replyTo: replyTo, editOf: editOf));
    final id = '\$sent${sent.length}';
    messages.putIfAbsent(chatId, () => []).add(msg(id, text, ts: 1000 + sent.length, me: true, chat: chatId));
    return id;
  }

  @override
  Future<void> deleteMessage(String chatId, String eventId) async => deleted.add(eventId);

  @override
  Future<void> react(String chatId, String eventId, String key, {required bool on}) async =>
      reactions.add('${on ? '+' : '-'}$key@$eventId');

  /// What the node answers about a chat's reactions; null stands for a node that cannot say.
  ReactionChoices? choices;

  @override
  Future<ReactionChoices> reactionChoices(String chatId) async =>
      choices ?? (throw const GatewayException('unsupported', 'no'));

  @override
  Future<void> markRead(String chatId) async {}

  @override
  Future<void> typing(String chatId, {required bool on}) async {
    typed.add((chatId, on));
  }

  final typed = <(String, bool)>[];

  @override
  Future<BridgedChat> setAgentAccess(String chatId, bool allow) async {
    accessCalls.add((chat: chatId, allow: allow));
    final i = chatList.indexWhere((c) => c.id == chatId);
    final old = chatList[i];
    final updated = chatOf(
      id: old.id,
      platform: old.platform,
      title: old.title,
      access: allow,
      caps: old.caps,
      activity: old.activityAt,
    );
    chatList[i] = updated;
    return updated;
  }

  final votes = <String>[];
  final polls = <String>[];
  final mediaSent = <({String chat, String name, String mime, int size, String caption, bool voice})>[];
  List<PluginInfo> pluginList = [];

  @override
  Future<String> sendMedia(
    String chatId,
    Uint8List bytes, {
    required String name,
    required String mime,
    String caption = '',
    String replyTo = '',
    bool voice = false,
    int width = 0,
    int height = 0,
    int durationMs = 0,
    bool silent = false,
    int scheduleAt = 0,
    bool viewOnce = false,
    bool videoNote = false,
  }) async {
    if (viewOnce || videoNote) sendOptions.add('${viewOnce ? 'viewonce' : ''}${videoNote ? 'videonote' : ''}');
    mediaSent.add((chat: chatId, name: name, mime: mime, size: bytes.length, caption: caption, voice: voice));
    return '\$media${mediaSent.length}';
  }

  @override
  Future<String> startPoll(
    String chatId, {
    required String question,
    required List<String> answers,
    int maxSelections = 1,
    bool hidden = false,
  }) async {
    polls.add('$chatId|$question|${answers.join(',')}|$maxSelections|$hidden');
    return '\$poll${polls.length}';
  }

  @override
  Future<void> vote(String chatId, String pollId, List<String> answers) async =>
      votes.add('$chatId|$pollId|${answers.join(',')}');

  /// Chats read on their own (with a bot's info), by id; a chat not here is answered from [chatList].
  final Map<String, BridgedChat> chatInfo = {};
  final pressed = <String>[];
  final sendOptions = <String>[];
  final ops = <String>[];

  @override
  Future<void> forward(String chatId, List<String> messageIds, String toChatId, {bool hideAuthor = false}) async =>
      ops.add('forward $chatId ${messageIds.join(',')} > $toChatId');

  /// Every forward to several chats: chat, ids, targets, whether the author is hidden, the comment.
  final manyForwards = <({String chat, List<String> ids, List<String> targets, bool hide, String comment})>[];
  final keptMedia = <String>[];

  @override
  Future<List<ForwardResult>> forwardMany(
    String chatId,
    List<String> messageIds,
    List<String> targets, {
    bool hideAuthor = false,
    String comment = '',
  }) async {
    manyForwards.add((chat: chatId, ids: messageIds, targets: targets, hide: hideAuthor, comment: comment));
    return [for (final t in targets) ForwardResult(to: t, ok: true, mode: 'copy', sent: messageIds.length)];
  }

  @override
  Future<String> keepMedia(String mediaUrl, {String chat = ''}) async {
    keptMedia.add(mediaUrl);
    return 'file-${keptMedia.length}';
  }

  @override
  Future<String> startThread(String chatId, String messageId, String name) async {
    ops.add('thread $messageId $name');
    return 'thread-chat';
  }

  @override
  Future<void> pinMessage(String chatId, String messageId, {required bool on}) async =>
      ops.add('${on ? 'pin' : 'unpin'} $messageId');

  @override
  Future<void> star(String chatId, String messageId, {required bool on}) async =>
      ops.add('${on ? 'star' : 'unstar'} $messageId');

  @override
  Future<void> setDisappear(String chatId, int seconds) async => ops.add('ttl $seconds');

  @override
  Future<String> sendRich(
    String chatId,
    String kind, {
    double lat = 0,
    double lng = 0,
    String name = '',
    String address = '',
    String phone = '',
    String replyTo = '',
    bool silent = false,
  }) async {
    ops.add('$kind $lat,$lng $name $phone');
    return '\$rich${ops.length}';
  }

  ButtonResult pressResult = const ButtonResult(text: 'ok');

  @override
  Future<BridgedChat?> chat(String chatId) async =>
      chatInfo[chatId] ??
      [
        for (final c in chatList)
          if (c.id == chatId) c,
      ].firstOrNull;

  @override
  Future<ButtonResult> pressButton(String chatId, String messageId, String button) async {
    pressed.add('$chatId|$messageId|$button');
    return pressResult;
  }

  @override
  Future<List<PluginInfo>> plugins() async => pluginList;

  /// What the node's plugins answer to a tap, by default a vote with the answers the widget sent.
  final pluginCalls = <String>[];
  Object? Function(String chat, String message, String handler, Map<String, dynamic> data)? onPluginAction;
  Object? composerList = const [];

  @override
  Future<Object?> pluginAction(String chatId, String messageId, String handler, Map<String, dynamic> data) async {
    pluginCalls.add('$chatId|$messageId|$handler');
    final f = onPluginAction;
    if (f != null) return f(chatId, messageId, handler, data);
    return {
      'actions': [
        {'type': 'vote', 'poll': messageId, 'answers': data['answers']},
      ],
    };
  }

  @override
  Future<Object?> composerEntries(String chatId) async => composerList;

  @override
  Future<String> startDm(String platform, String login, String identifier) async => 'chat1';

  // ── groups ──
  GroupTypes groupTypesFor = const GroupTypes();
  GroupDetails? groupDetails;
  final groupCalls = <String>[];
  Object? groupFailure;
  GroupOutcome groupOutcome = const GroupOutcome(ok: true);
  final Map<String, PersonRef> people = {};
  List<PersonRef> contactList = const [];
  NewGroup created = const NewGroup(chatId: 'group1');

  void _groupCall(String what) {
    groupCalls.add(what);
    final f = groupFailure;
    if (f != null) {
      groupFailure = null;
      throw f;
    }
  }

  @override
  Future<GroupTypes> groupTypes(String platform) async {
    _groupCall('types:$platform');
    return groupTypesFor;
  }

  @override
  Future<PersonRef> resolvePerson(String platform, String login, String identifier) async {
    _groupCall('resolve:$platform:$login:$identifier');
    return people[identifier] ??
        (throw const GatewayException('M_NOT_FOUND', 'Identifier not found', status: 404, source: 'bridge'));
  }

  @override
  Future<List<PersonRef>> contacts(String platform, String login) async {
    _groupCall('contacts:$platform:$login');
    return contactList;
  }

  @override
  Future<List<PersonRef>> searchPeople(String platform, String login, String query) async {
    _groupCall('search:$platform:$login:$query');
    return [
      for (final p in contactList)
        if (p.label.toLowerCase().contains(query.toLowerCase())) p,
    ];
  }

  @override
  Future<String> uploadAvatar(Uint8List bytes, String mime) async {
    _groupCall('avatar:$mime:${bytes.length}');
    return 'mxc://s.test/pic';
  }

  @override
  Future<NewGroup> createGroup({
    required String platform,
    required String login,
    required String type,
    required String name,
    String topic = '',
    String username = '',
    String avatarMxc = '',
    List<String> participants = const [],
    int disappearMs = 0,
  }) async {
    _groupCall(
      'create:$platform:$login:$type:$name:$topic:$username:$avatarMxc:${participants.join(',')}:$disappearMs',
    );
    return created;
  }

  @override
  Future<GroupDetails> group(String chatId) async {
    _groupCall('group:$chatId');
    return groupDetails ?? (throw const GatewayException('bad_request', 'this chat is not a group', status: 400));
  }

  /// What `profile` answers by chat id and user id ("chat|user"); a chat with none gets a thin profile, as a network that says no more would.
  final profiles = <String, BridgedProfile>{};
  final profileCalls = <String>[];

  @override
  Future<BridgedProfile> profile(String chatId, {String userId = ''}) async {
    profileCalls.add('$chatId|$userId');
    final p = profiles['$chatId|$userId'];
    if (p != null) return p;
    final c = chatList.where((c) => c.id == chatId).firstOrNull;
    if (c == null) throw const GatewayException('not_found', 'no such chat', status: 404);
    return BridgedProfile(
      chatId: chatId,
      platform: c.platform,
      kind: userId.isEmpty ? c.kind : 'dm',
      userId: userId,
      name: userId.isEmpty ? c.title : userId,
    );
  }

  @override
  Future<GroupOutcome> editGroup(String chatId, {String? name, String? topic, String avatarMxc = ''}) async {
    _groupCall('edit:$chatId:${name ?? '-'}:${topic ?? '-'}:$avatarMxc');
    return groupOutcome;
  }

  @override
  Future<GroupOutcome> addMember(String chatId, String user) async {
    _groupCall('add:$chatId:$user');
    return groupOutcome;
  }

  @override
  Future<GroupOutcome> removeMember(String chatId, String user) async {
    _groupCall('remove:$chatId:$user');
    return groupOutcome;
  }

  @override
  Future<GroupOutcome> setRole(String chatId, String user, {required bool admin}) async {
    _groupCall('role:$chatId:$user:${admin ? 'admin' : 'member'}');
    return groupOutcome;
  }

  @override
  Future<GroupOutcome> leaveGroup(String chatId) async {
    _groupCall('leave:$chatId');
    return groupOutcome;
  }

  @override
  String? mediaUrl(String relative, {String chat = ''}) => relative.isEmpty ? null : 'http://example.test/$relative';

  @override
  Stream<GatewayEvent> events() => _events.stream;
}

class FakeAgentApi implements AgentApi {
  final started = <Map<String, dynamic>>[];
  final cancelled = <String>[];
  final answers = <String>[];
  final cleared = <String>[];
  final List<Map<String, dynamic>> runScript = [];
  List<({String role, String text, DateTime at})> history = [];

  /// Where the node says the thread lives, once it does ('' from a node that does not say).
  String threadSpace = '';
  String threadRoom = '';
  int _runs = 0;

  @override
  Future<List<AgentChoice>> agents() async => const [
    AgentChoice(id: 'brain', name: 'Decillion', kind: 'brain'),
    AgentChoice(id: 'a1', name: 'Researcher', kind: 'agent'),
  ];

  @override
  Future<({String runId, String status, String agentName})> start({
    required String agent,
    required String instruction,
    required String threadKey,
    required Map<String, dynamic> context,
    bool computer = true,
    bool memory = true,
    String submission = '',
  }) async {
    started.add({
      'agent': agent,
      'instruction': instruction,
      'thread_key': threadKey,
      'context': context,
      'computer': computer,
    });
    return (runId: 'run-${++_runs}', status: 'queued', agentName: agent == 'brain' ? 'Decillion' : 'Researcher');
  }

  @override
  Future<Map<String, dynamic>> run(String runId) async =>
      runScript.isEmpty ? {'status': 'done', 'reply': 'Dana wants the invoice today.'} : runScript.removeAt(0);

  @override
  Future<void> cancel(String runId) async => cancelled.add(runId);

  @override
  Future<void> answer(String runId, String questionId, String answer) async =>
      answers.add('$runId/$questionId/$answer');

  /// The room the node makes for a chat nobody asked about yet ('' = the node cannot say).
  String openedSpace = '';
  String openedRoom = '';
  @override
  Future<({String spaceId, String roomId})?> openRoom(String chatId) async =>
      openedSpace.isEmpty ? null : (spaceId: openedSpace, roomId: openedRoom);

  @override
  Future<List<({String role, String text, DateTime at})>> thread(String key) async => history;

  @override
  Future<AgentThread> readThread(String key) async =>
      AgentThread(lines: history, spaceId: threadSpace, roomId: threadRoom);

  @override
  Future<void> clear(String key) async => cleared.add(key);
}

/// The payments gateway, recording what was asked of it.
class FakeBalePayApi implements BalePayApi {
  BalePayInfo baleInfo = BalePayInfo.off;
  final baleCheckouts = <String>[];
  final baleStatusCalls = <String>[];

  /// What each status poll answers, in order (the last one repeats).
  final List<BalePayStatus> baleStatuses = [];
  Object? baleCheckoutError;

  @override
  Future<BalePayInfo> balePayInfo() async => baleInfo;

  @override
  Future<BaleCheckout> balePayCheckout(String packId) async {
    baleCheckouts.add(packId);
    final err = baleCheckoutError;
    if (err != null) throw err;
    final pack = baleInfo.packs.firstWhere((p) => p.id == packId);
    return BaleCheckout(
      payment: BalePayment(
        id: 'pay1',
        status: BalePayStatus.pending,
        credits: pack.credits,
        priceToman: pack.priceToman,
        expiresAt: DateTime.now().add(const Duration(minutes: 30)),
      ),
      code: 'ABCD-2345',
      bot: baleInfo.bot,
      botUrl: 'https://ble.ir/${baleInfo.bot}',
      startUrl: 'https://ble.ir/${baleInfo.bot}?start=ABCD2345',
    );
  }

  @override
  Future<BalePayment> balePayStatus(String paymentId) async {
    baleStatusCalls.add(paymentId);
    final status = baleStatuses.length > 1
        ? baleStatuses.removeAt(0)
        : (baleStatuses.isEmpty ? BalePayStatus.pending : baleStatuses.first);
    return BalePayment(id: paymentId, status: status, credits: 500, priceToman: 50000);
  }
}
