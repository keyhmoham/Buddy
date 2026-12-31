import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/l10n/l10n.dart';
import 'package:tooti/src/domain/models/found_at.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger_find.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/found/found_actions.dart' show FoundActions;
import 'package:tooti/src/features/messengers/presentation/found/found_post.dart';
import 'package:tooti/src/features/messengers/presentation/found/found_sheets.dart';
import 'package:tooti/src/features/messengers/presentation/found/messenger_links.dart';
import 'package:tooti/src/features/messengers/presentation/found/network_search.dart';
import 'package:tooti/src/features/messengers/presentation/profile/found_profile.dart';

import '../../support/test_app.dart';
import '../messengers/fakes.dart';
import '../messengers/themed.dart';
import 'fake_finder.dart';

const ann = 'did:plc:ann';
String uri(String key) => 'at://$ann/app.bsky.feed.post/$key';
BridgedMedia pic(String id) => BridgedMedia(url: 'media/$id', mime: 'image/jpeg', width: 4, height: 3);
Found post(
  String key,
  String text, {
  String html = '',
  String by = '',
  bool pinned = false,
  int depth = 0,
  List<BridgedMedia> album = const [],
  Found? quote,
  FoundCard? card,
  String kind = 'text',
  BridgedMedia? media,
  String warning = '',
  List<String> can = const [],
  List<String> did = const [],
}) => Found(
  kind: 'posts',
  id: uri(key),
  title: 'Ann',
  handle: 'ann.test',
  author: ann,
  open: 'page',
  url: 'https://bsky.app/profile/$ann/post/$key',
  message: BridgedMessage(
    id: uri(key),
    chatId: '',
    sender: const BridgedSender(id: ann, name: 'Ann'),
    kind: kind,
    body: text,
    html: html,
    ts: 1700000000000,
    media: media,
  ),
  by: by,
  pinned: pinned,
  depth: depth,
  album: album,
  quote: quote,
  card: card,
  warning: warning,
  likes: 3,
  can: can,
  did: did,
);
const annFound = Found(
  kind: 'people',
  id: ann,
  title: 'Ann',
  handle: 'ann.test',
  text: 'I bake.',
  open: 'page',
  url: 'https://bsky.app/profile/$ann',
);

void main() {
  late FakeFinderApi api;
  late TestApp deps;
  late NetworkSearch search;
  final left = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    left.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (c) async {
        if (c.method == 'launch') left.add('${(c.arguments as Map)['url']}');
        return true;
      },
    );
    api = FakeFinderApi()
      ..chatList = [chatOf()]
      ..platformList = [
        findPlatform('bluesky', 'Bluesky', blueskyFinds, login: false),
        findPlatform('discord', 'Discord', const [FindOffer(kind: 'apps')]),
        findPlatform('linkedin', 'LinkedIn', const [FindOffer(kind: 'people', careful: 'account_risk')]),
      ];
  });

  Future<void> open(
    WidgetTester t,
    Found f, {
    String platform = 'bluesky',
    bool login = false,
    Locale locale = const Locale('en'),
  }) async {
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    if (login) api.platformList = [findPlatform('bluesky', 'Bluesky', blueskyFinds)];
    await t.runAsync(() async {
      deps = fakeDeps(messenger: api);
      await deps.messengers!.init();
      await pumpEventQueue();
      search = NetworkSearch(deps.messengers!, api);
    });
    final messengers = deps.messengers!;
    addTearDown(() {
      search.dispose();
      messengers.dispose();
    });
    late BuildContext at;
    await t.pumpWidget(
      deps.wrap(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (c) {
                at = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    final s = search.sources.firstWhere((x) => x.platform == platform);
    unawaited(FoundActions(search).open(at, FoundAt(s, f)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  testWidgets(
    'a person opens in Tooti with their counts, tabs and posts; a tab is asked for once and more comes with the scroll',
    (t) async {
      api.pages[ann] = FoundPage(
        about: annFound,
        facts: const [('followers', 1200), ('posts', 40), ('joined', 1681275237000), ('unknown', 5)],
        tabs: const ['posts', 'media'],
        tab: 'posts',
        hits: [for (var i = 0; i < 30; i++) post('p$i', 'Bread number $i', pinned: i == 0, by: i == 1 ? 'Bob' : '')],
        next: 'n1',
      );
      api.pages['$ann/posts/n1'] = FoundPage(tab: 'posts', hits: [post('last', 'The oldest bread')]);
      api.pages['$ann/media'] = FoundPage(
        tab: 'media',
        hits: [
          post('m', '', album: [pic('1'), pic('2'), pic('3')], kind: 'image', media: pic('1')),
        ],
      );
      await open(t, annFound);
      expect(find.byType(FoundProfilePage), findsOneWidget);
      expect(find.text('1.2K'), findsOneWidget);
      expect(find.text('April 2023'), findsOneWidget);
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.textContaining('Reposted by'), findsOneWidget);
      expect(api.paged.first, 'bluesky:$ann');
      await t.drag(find.byType(CustomScrollView), const Offset(0, -6000));
      await settle(t);
      expect(api.paged.last, 'bluesky:$ann/posts/n1/hits');
      await t.drag(find.byType(CustomScrollView), const Offset(0, -6000));
      await settle(t);
      expect(find.textContaining('The oldest bread', findRichText: true), findsOneWidget);
      await t.drag(find.byType(CustomScrollView), const Offset(0, 9000));
      await settle(t);
      await t.tap(find.text('Media'));
      await settle(t);
      expect(find.byType(FoundPicture), findsNWidgets(3));
      await t.tap(find.text('Posts'));
      await settle(t);
      expect(api.paged.where((p) => p.endsWith('/hits')), hasLength(2));
      expect(left, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('a post opens with what it answers and its replies, and its links to people open here too', (t) async {
    final main = post(
      'k1',
      'Hello @bob and #bread',
      html: 'Hello <a href="https://bsky.app/profile/did:plc:bob">@bob</a>',
    );
    api.pages[uri('k1')] = FoundPage(
      about: main,
      tab: 'replies',
      above: [post('up', 'The question')],
      hits: [post('r1', 'First answer'), post('r2', 'Answer to it', depth: 1)],
    );
    api.pages['did:plc:bob'] = const FoundPage(
      about: Found(kind: 'people', id: 'did:plc:bob', title: 'Bob'),
      tabs: ['posts'],
      tab: 'posts',
    );
    await open(t, main);
    for (final s in ['The question', 'First answer', 'Answer to it']) {
      expect(find.textContaining(s, findRichText: true), findsOneWidget);
    }
    await t.tapOnText(find.textRange.ofSubstring('@bob'));
    await settle(t);
    expect(api.paged.last, 'bluesky:did:plc:bob');
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Nothing here yet.'), findsOneWidget);
    expect(left, isEmpty);
  });

  testWidgets('a quoted post opens its own page, a web page it points to leaves Tooti', (t) async {
    final main = post(
      'k1',
      'See',
      quote: post('q', 'Quoted words'),
      card: const FoundCard(url: 'https://news.test/a', title: 'The article'),
    );
    api.pages[uri('k1')] = FoundPage(about: main, tab: 'replies');
    api.pages[uri('q')] = FoundPage(about: post('q', 'Quoted words'), tab: 'replies');
    await open(t, main);
    await t.tap(find.text('The article'));
    await settle(t);
    expect(left, ['https://news.test/a']);
    await t.tap(find.text('Quoted words'));
    await settle(t);
    expect(api.paged.last, 'bluesky:${uri('q')}');
  });

  testWidgets('a video shows its still, and a sensitive one stays covered', (t) async {
    const v = BridgedMedia(url: 'media/v', mime: 'video/mp4', width: 16, height: 9);
    final main = post(
      'k1',
      'Watch',
      kind: 'video',
      media: v,
      card: const FoundCard(picture: 'media/still'),
    );
    api.pages[uri('k1')] = FoundPage(
      about: main,
      tab: 'replies',
      hits: [post('r', 'Mine', kind: 'image', media: pic('9'), warning: 'sensitive')],
    );
    await open(t, main);
    expect(find.byKey(const ValueKey('found-video')), findsOneWidget);
    expect(find.byType(FoundPicture), findsOneWidget);
    await t.tap(find.text('Show it'));
    await settle(t);
    expect(find.byType(FoundPicture), findsNWidgets(2));
  });

  testWidgets('a page that could not be read says why and can be asked again', (t) async {
    api.pages[ann] = const GatewayException('x', 'Broken');
    await open(t, annFound);
    expect(find.text('Broken'), findsOneWidget);
    expect(find.text('Ann'), findsOneWidget); // what the search said stands
    api.pages[ann] = const FoundPage(about: annFound, message: 'start', tabs: ['posts'], tab: 'posts');
    await t.tap(find.text('Try again'));
    await settle(t);
    expect(find.text('Broken'), findsNothing);
    // Writing takes an account: without one, connecting it is offered.
    await t.tap(find.byKey(const ValueKey('profile-message')));
    await settle(t);
    expect(find.text('Connect your Bluesky account to do that.'), findsOneWidget);
  });

  testWidgets('a Discord app is shown whole without asking again; only adding it leaves', (t) async {
    const app = Found(
      kind: 'apps',
      id: 'a1',
      title: 'MusicBot',
      open: 'page',
      page: FoundPage(
        about: Found(kind: 'apps', id: 'a1', title: 'MusicBot', text: 'Plays music.'),
        facts: [('servers', 90000)],
        tags: ['Music'],
        commands: [('/play', 'Plays a song')],
        links: [ProfileLink(label: 'Privacy policy', url: 'https://bot.test/p')],
        act: 'install',
        actUrl: 'https://discord.com/oauth2/authorize?client_id=a1',
      ),
    );
    await open(t, app, platform: 'discord');
    expect(api.paged, isEmpty);
    for (final s in ['/play', 'Plays a song', 'Music', 'Privacy policy', 'Add it on Discord']) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.text('Nothing here yet.'), findsNothing);
  });

  testWidgets('a server says why its messages are not here', (t) async {
    await open(
      t,
      const Found(
        kind: 'servers',
        id: 's1',
        title: 'Flutter',
        text: 'About us',
        open: 'page',
        url: 'https://discord.com/x',
        page: FoundPage(act: 'join', actUrl: 'https://discord.com/x', note: 'server_closed'),
      ),
      platform: 'discord',
    );
    expect(find.text('About us', findRichText: true), findsOneWidget);
    expect(find.textContaining('only to its members'), findsOneWidget);
    expect(find.text('Join on Discord'), findsOneWidget);
  });

  testWidgets('a LinkedIn person is written to from Tooti, and the chat opens', (t) async {
    await open(
      t,
      const Found(
        kind: 'people',
        id: 'urn:li:fsd_profile:1',
        title: 'Dana',
        open: 'page',
        page: FoundPage(message: 'first', note: 'profile_closed'),
      ),
      platform: 'linkedin',
    );
    expect(find.textContaining('LinkedIn lets no other app'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('profile-message')));
    await settle(t);
    await t.enterText(find.byType(TextField), ' Hi Dana ');
    api.refuse = const GatewayException('x', 'Not now');
    await t.pump();
    await t.tap(find.text('Send'));
    await settle(t);
    await settle(t);
    // Refused, it is there to be sent again.
    expect(find.text('Hi Dana'), findsOneWidget);
    api.refuse = null;
    await t.tap(find.text('Send'));
    await settle(t);
    await settle(t);
    expect(api.firsts, ['urn:li:fsd_profile:1:Hi Dana']);
    expect(find.byType(BridgedRoomPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  group('acting on a post', () {
    const all = ['like', 'repost', 'reply', 'quote'];
    Finder on(String act, String key) => find.byKey(ValueKey('found-$act-${uri(key)}'));
    Finder shows(String act, String key, String n) => find.descendant(of: on(act, key), matching: find.text(n));

    testWidgets('a like shows at once, on every place of the post, and is taken back with a tap or when refused', (
      t,
    ) async {
      final a = post('k1', 'Hello', can: all);
      api.pages[ann] = FoundPage(about: annFound, tabs: const ['posts'], tab: 'posts', hits: [a]);
      api.pages[uri('k1')] = FoundPage(
        about: a,
        tab: 'replies',
        hits: [
          post('r', 'Liked before', can: all, did: const ['like']),
        ],
      );
      await open(t, annFound, login: true);
      await t.tap(on('like', 'k1'));
      await settle(t);
      expect(shows('like', 'k1', '4'), findsOneWidget);
      await t.tap(find.textContaining('Hello', findRichText: true));
      await settle(t);
      expect(shows('like', 'k1', '4'), findsOneWidget);
      await t.tap(on('like', 'k1'));
      await t.tap(on('like', 'r'));
      await settle(t);
      expect(shows('like', 'k1', '3'), findsOneWidget);
      expect(shows('like', 'r', '2'), findsOneWidget);
      expect(api.acts, ['like:${uri('k1')}', 'unlike:${uri('k1')}', 'unlike:${uri('r')}']);
      api.refuse = const GatewayException('x', 'Not now');
      await t.tap(on('like', 'k1'));
      await settle(t);
      expect(shows('like', 'k1', '3'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
    });

    testWidgets('a repost is chosen from repost and quote', (t) async {
      api.pages[uri('k1')] = FoundPage(
        about: post('k1', 'Hello', can: all),
        tab: 'replies',
      );
      await open(t, post('k1', 'Hello', can: all), login: true);
      await t.tap(on('repost', 'k1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Repost'));
      await t.pumpAndSettle();
      expect(api.acts, ['repost:${uri('k1')}']);
      await t.tap(on('repost', 'k1')); // taking it back asks nothing
      await t.pumpAndSettle();
      expect(api.acts.last, 'unrepost:${uri('k1')}');
      await t.tap(on('repost', 'k1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Quote with your own words'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('found-reply-text')), 'So true');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('found-reply-send')));
      await t.pumpAndSettle();
      expect(api.acts.last, 'quote:${uri('k1')}:So true');
    });

    testWidgets(
      'a reply keeps what was typed when refused, then takes its place in the thread; deleting it asks first',
      (t) async {
        api.pages[uri('k1')] = FoundPage(
          about: post('k1', 'Hello', can: all),
          tab: 'replies',
          hits: [
            post('r1', 'First', can: all),
            post('r2', 'Second', can: all),
          ],
        );
        await open(t, post('k1', 'Hello', can: all), login: true);
        await t.tap(on('reply', 'r1'));
        await t.pumpAndSettle();
        final send = find.byKey(const ValueKey('found-reply-send'));
        expect(t.widget<FilledButton>(send).onPressed, isNull);
        await t.enterText(find.byKey(const ValueKey('found-reply-text')), '👨‍👩‍👧' * 301);
        await t.pump();
        expect(find.text('-1'), findsOneWidget);
        expect(t.widget<FilledButton>(send).onPressed, isNull);
        await t.enterText(find.byKey(const ValueKey('found-reply-text')), 'My answer');
        api.refuse = const GatewayException('x', 'Not now');
        await t.pump();
        await t.tap(send);
        await t.pumpAndSettle();
        expect(find.text('Not now'), findsOneWidget);
        expect(find.text('My answer'), findsOneWidget);
        api.refuse = null;
        await t.tap(send);
        await t.pumpAndSettle();
        expect(find.byType(FoundReplySheet), findsNothing);
        double y(String s) => t.getTopLeft(find.textContaining(s, findRichText: true)).dy;
        expect(y('First') < y('My answer') && y('My answer') < y('Second'), isTrue);
        expect(shows('reply', 'r1', '1'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('found-delete-new')));
        await t.pumpAndSettle();
        expect(api.acts.where((a) => a.startsWith('delete')), isEmpty);
        await t.tap(find.byType(Checkbox));
        await t.pumpAndSettle();
        await t.tap(find.text('Delete').last);
        await t.pumpAndSettle();
        expect(api.acts.last, 'delete:new');
        expect(find.textContaining('My answer', findRichText: true), findsNothing);
      },
    );

    testWidgets('a closed post says so; without an account connecting one is offered; a person is followed', (t) async {
      api.pages[ann] = FoundPage(
        about: Found.fromJson(const {
          'kind': 'people',
          'id': ann,
          'title': 'Ann',
          'can': ['follow'],
        }),
        tabs: const ['posts'],
        tab: 'posts',
        hits: [
          post('k1', 'Hello', can: const ['like']),
        ],
      );
      await open(t, annFound);
      await t.tap(on('like', 'k1'));
      await settle(t);
      expect(find.text('Connect your Bluesky account to do that.'), findsOneWidget);
      expect(api.acts, isEmpty);
    });

    testWidgets('following shows at once', (t) async {
      api.pages[ann] = FoundPage(
        about: Found.fromJson(const {
          'kind': 'people',
          'id': ann,
          'title': 'Ann',
          'can': ['follow'],
        }),
        tabs: const ['posts'],
        tab: 'posts',
        hits: [
          post('k1', 'Hello', can: const ['like']),
        ],
      );
      await open(t, annFound, login: true);
      await t.tap(find.text('Follow'));
      await settle(t);
      expect(find.text('Following'), findsOneWidget);
      expect(api.acts, ['follow:$ann']);
      await t.tap(on('reply', 'k1'));
      await settle(t);
      expect(find.textContaining('limits who can reply'), findsOneWidget);
    });
  });

  testWidgets('a server the person is in lists its channels, and one opens as a chat', (t) async {
    const server = Found(kind: 'joined', id: 'guild:5', title: 'Flutter Devs', joined: true, open: 'page');
    api.pages['guild:5'] = const FoundPage(
      about: server,
      tabs: ['channels'],
      tab: 'channels',
      hits: [
        Found(
          kind: 'channels',
          id: '10',
          title: '#questions',
          where: 'Help',
          text: 'Ask here',
          chatId: 'chat1',
          open: 'chat',
        ),
      ],
    );
    await open(t, server, platform: 'discord');
    expect(find.textContaining('Help'), findsOneWidget);
    await t.tap(find.text('#questions'));
    await settle(t);
    expect(find.byType(BridgedRoomPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('it reads right to left in Persian on a narrow phone', (t) async {
    api.pages[ann] = FoundPage(
      about: annFound,
      facts: const [('followers', 1200), ('following', 5), ('posts', 40), ('joined', 1681275237000)],
      tabs: const ['posts', 'replies', 'media', 'videos', 'feeds', 'packs'],
      tab: 'posts',
      hits: [post('a', 'سلام', by: 'A very long name of someone who reposted this very post')],
    );
    await open(t, annFound, locale: const Locale('fa'));
    expect(find.text('دنبال‌کننده'), findsOneWidget);
    expect(find.text('درباره'), findsOneWidget);
    expect(find.byType(FoundPostView), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('bsky.app addresses name the page they show', () {
    expect(blueskyTarget('https://bsky.app/profile/ann.test'), 'ann.test');
    expect(blueskyTarget('https://bsky.app/profile/did:plc:a/post/k'), 'at://did:plc:a/app.bsky.feed.post/k');
    expect(blueskyTarget('https://bsky.app/profile/a.b/feed/f'), 'at://a.b/app.bsky.feed.generator/f');
    expect(blueskyTarget('https://bsky.app/profile/a.b/lists/l'), 'at://a.b/app.bsky.graph.list/l');
    expect(blueskyTarget('https://bsky.app/starter-pack/a.b/p'), 'at://a.b/app.bsky.graph.starterpack/p');
    expect(blueskyTarget('https://bsky.app/hashtag/%D9%81'), '#ف');
    for (final u in [
      'https://bsky.app/',
      'https://bsky.app/settings',
      'https://evil.test/profile/ann.test',
      'https://bsky.app/hashtag/%E0%A4%A',
      'nope',
    ]) {
      expect(blueskyTarget(u), '', reason: u);
    }
  });

  test('a page reads what the node sends', () {
    final f = Found.fromJson({
      'kind': 'posts',
      'id': 'x',
      'album': [
        {'url': 'a'},
        {'url': 'b'},
      ],
      'card': {'url': 'https://a.test', 'title': 'T'},
      'quote': {'kind': 'posts', 'id': 'q'},
      'author': 'did:1',
      'by': 'B',
      'pinned': true,
      'depth': 2,
      'page': {
        'banner': 'b',
        'facts': [
          {'key': 'posts', 'value': 4},
        ],
        'commands': [
          {'name': '/a', 'text': 't'},
        ],
        'links': [
          {'label': 'l', 'url': 'u'},
        ],
        'tabs': ['posts'],
        'tab': 'posts',
        'above': [
          {'kind': 'posts', 'id': 'up'},
        ],
        'hits': null,
        'act': 'join',
        'act_url': 'z',
        'note': 'server_closed',
      },
    });
    expect(
      (f.album.length, f.card!.title, f.quote!.id, f.author, f.by, f.pinned, f.depth),
      (2, 'T', 'q', 'did:1', 'B', true, 2),
    );
    final p = f.page!;
    expect(
      (
        p.banner,
        p.facts.single,
        p.commands.single,
        p.links.single.url,
        p.above.single.id,
        p.hits.length,
        p.actUrl,
        p.note,
      ),
      ('b', ('posts', 4), ('/a', 't'), 'u', 'up', 0, 'z', 'server_closed'),
    );
  });
}
