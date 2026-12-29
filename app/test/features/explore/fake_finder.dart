import 'package:buddy/src/data/services/messenger_api.dart';
import 'package:buddy/src/domain/models/gateway_exception.dart';
import 'package:buddy/src/domain/models/messenger_find.dart';
import 'package:buddy/src/domain/models/messenger_group.dart';
import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';

import '../messengers/fakes.dart';

/// A gateway that can be searched: it answers what a test set for `platform/kind` and records what was asked.
class FakeFinderApi extends FakeMessengerApi implements MessengerFinder, ChatSearcher {
  final asked = <String>[];
  final Map<String, Object> answers = {};
  final joined = <String>[],
      started = <String>[],
      sponsored = <String>[],
      forgotten = <String>[],
      readMarks = <String>[];
  final Map<String, FoundPeek> peeks = {};
  List<KeptMessage> keptMessages = [];
  void Function(String target)? onJoin;

  /// The chat a join leads to, by what was joined.
  final Map<String, String> joins = {};

  /// Searches inside chats, by `chat/words[/cursor]`, and what was asked.
  final Map<String, Object> matches = {}, memberMatches = {};
  final searched = <String>[];

  T _scripted<T>(Map<String, Object> from, T none, List<String> key) {
    final k = key.where((s) => s.isNotEmpty).join('/');
    searched.add(k);
    final a = from[k];
    if (a is Exception) throw a;
    return a as T? ?? none;
  }

  @override
  Future<ChatMatches> searchChat(String chatId, String query, {String cursor = ''}) async =>
      _scripted(matches, const ChatMatches(), [chatId, query, cursor]);

  @override
  Future<MemberPage> searchMembers(String chatId, String query, {String cursor = ''}) async =>
      _scripted(memberMatches, const MemberPage(), [chatId, query, cursor]);

  /// A long chat: its messages, oldest first, read a page at a time from the end.
  List<BridgedMessage> long = [];
  int reads = 0;

  @override
  Future<({List<BridgedMessage> messages, String next})> history(
    String chatId, {
    String before = '',
    int limit = 40,
  }) async {
    if (long.isEmpty) return super.history(chatId, before: before, limit: limit);
    reads++;
    final end = before.isEmpty ? long.length : long.indexWhere((m) => m.id == before);
    final from = end > limit ? end - limit : 0;
    return (messages: long.sublist(from, end), next: from == 0 ? '' : long[from].id);
  }

  @override
  Future<void> markRead(String chatId) async => readMarks.add(chatId);

  @override
  Future<FindPage> find(
    String platform,
    String login,
    String kind,
    String query, {
    String cursor = '',
    int limit = 20,
    String media = '',
    String sort = '',
    bool check = false,
    int payStars = 0,
  }) async {
    asked.add(
      [
        platform,
        kind,
        query,
        if (cursor.isNotEmpty) 'after:$cursor',
        if (media.isNotEmpty) media,
        if (sort.isNotEmpty) sort,
        if (check) 'check',
        if (payStars > 0) 'pay:$payStars',
      ].join('/'),
    );
    final key = '$platform/$kind${check ? '/check' : ''}${cursor.isEmpty ? '' : '/$cursor'}';
    final a = answers[key];
    if (a is Exception) throw a;
    if (a is Future<FindPage>) return a;
    return a as FindPage? ?? const FindPage();
  }

  @override
  Future<FoundPeek> peekFound(String platform, String login, String target) async =>
      peeks[target] ?? (throw const GatewayException('not_found', 'Not found'));

  /// Pages by `target`, with `/tab` for a tab's list and `/cursor` for more of one; what was asked goes in [paged].
  final Map<String, Object> pages = {};
  final paged = <String>[], firsts = <String>[];

  /// Asked before [pages], where the answer depends on the network.
  FoundPage? Function(String platform, String target, String cursor)? onPage;

  @override
  Future<FoundPage> foundPage(
    String platform,
    String login,
    String target, {
    String tab = '',
    String cursor = '',
    bool hitsOnly = false,
  }) async {
    final key = [target, if (tab.isNotEmpty) tab, if (cursor.isNotEmpty) cursor].join('/');
    paged.add('$platform:$key${hitsOnly ? '/hits' : ''}');
    final a = onPage?.call(platform, target, cursor) ?? pages[key];
    if (a is Exception) throw a;
    return a as FoundPage? ?? (throw const GatewayException('not_found', 'Not found'));
  }

  /// What was done to posts and people, and the answer the next act or reply fails with.
  final acts = <String>[];
  Exception? refuse;

  @override
  Future<void> actOnFound(String platform, String login, String target, String act, {bool on = true}) async {
    acts.add('${on ? '' : 'un'}$act:$target');
    if (refuse != null) throw refuse!;
  }

  @override
  Future<Found> replyToFound(String platform, String login, String target, String text, {bool quote = false}) async {
    acts.add('${quote ? 'quote' : 'reply'}:$target:$text');
    if (refuse != null) throw refuse!;
    return Found(
      kind: 'posts',
      id: 'new',
      title: 'Me',
      author: 'me',
      open: 'page',
      can: const ['like', 'delete'],
      message: BridgedMessage(
        id: 'new',
        chatId: '',
        sender: const BridgedSender(id: 'me', name: 'Me', me: true),
        kind: 'text',
        body: text,
        ts: 1700000000000,
      ),
    );
  }

  @override
  Future<String> firstMessage(String platform, String login, String target, String text) async {
    if (refuse != null) throw refuse!;
    firsts.add('$target:$text');
    return 'chat1';
  }

  @override
  Future<String> joinFound(String platform, String login, String target) async {
    joined.add(target);
    onJoin?.call(target);
    return joins[target] ?? target;
  }

  @override
  Future<String> startFound(String platform, String login, String target) async {
    started.add(target);
    return 'chat1';
  }

  @override
  Future<ButtonResult> openFoundApp(String platform, String login, String target) async =>
      const ButtonResult(url: 'https://app.test/', webApp: true);

  @override
  Future<void> sponsorEvent(String platform, String login, String ad, String event) async =>
      sponsored.add('$ad:$event');

  @override
  Future<List<KeptMessage>> searchKept(String query, {int limit = 20}) async => keptMessages;

  @override
  Future<void> forgetKept(String chatId) async => forgotten.add(chatId);
}

const telegramFinds = [
  FindOffer(kind: 'channels', discover: true),
  FindOffer(kind: 'groups'),
  FindOffer(kind: 'people'),
  FindOffer(kind: 'bots'),
  FindOffer(kind: 'apps', discover: true),
  FindOffer(kind: 'posts', quota: true),
  FindOffer(kind: 'messages', scope: 'mine'),
  FindOffer(kind: 'media', scope: 'mine', media: ['photo', 'video', 'file', 'link']),
];
const blueskyFinds = [
  FindOffer(kind: 'posts', public: true, sorts: ['latest', 'top']),
  FindOffer(kind: 'people', public: true),
  FindOffer(kind: 'feeds', public: true, discover: true),
];
const twitterFinds = [FindOffer(kind: 'people', careful: 'account_risk')];

MessengerPlatform findPlatform(
  String id,
  String name,
  List<FindOffer> finds, {
  bool login = true,
  List<String> places = const [],
}) => MessengerPlatform(
  id: id,
  name: name,
  state: 'up',
  support: 'supported',
  finds: finds,
  places: places,
  logins: [if (login) MessengerLogin(id: 'l-$id', name: name, state: 'CONNECTED', platform: id)],
);
