import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/l10n/l10n.dart';
import 'package:tooti/src/design/customization/default_theme_packs.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/tokens/app_icons.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_find.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/explore/presentation/explore_results.dart';
import 'package:tooti/src/features/explore/presentation/explore_search.dart';
import 'package:tooti/src/features/explore/presentation/explore_search_header.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/found/network_search.dart';

import '../../support/test_app.dart';
import '../messengers/fakes.dart';
import '../messengers/themed.dart';
import 'fake_finder.dart';

Found channel(String id, String title, {String ad = '', int members = 1200}) =>
    Found(kind: 'channels', id: id, title: title, handle: '@$id', members: members, open: 'peek', ad: ad);
Found post(String id, String text, {String warning = '', BridgedMedia? media}) => Found(
  kind: 'posts',
  id: 'c1',
  title: 'Dana',
  url: 'https://bsky.app/$id',
  open: 'link',
  warning: warning,
  likes: 3,
  message: msg(id, text, media: media, kind: media == null ? 'text' : 'image'),
);

void main() {
  late FakeFinderApi api;
  late TestApp deps;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = FakeFinderApi()
      ..chatList = [chatOf()]
      ..platformList = [
        findPlatform('telegram', 'Telegram', telegramFinds),
        findPlatform('bluesky', 'Bluesky', blueskyFinds, login: false),
        findPlatform('twitter', 'X', twitterFinds),
      ];
  });

  Future<NetworkSearch> ready() async {
    deps = fakeDeps(messenger: api);
    await deps.messengers!.init();
    await pumpEventQueue();
    return NetworkSearch(deps.messengers!, api);
  }

  group('what is asked', () {
    test('typing asks no network; pressing search asks each kind once', () async {
      final s = await ready();
      s.look('flu', {'channels', 'people'});
      s.look('flutter', {'channels', 'people'});
      await pumpEventQueue();
      expect(api.asked, isEmpty);
      s.submit();
      s.submit();
      await pumpEventQueue();
      expect(api.asked..sort(), ['bluesky/people/flutter', 'telegram/channels/flutter', 'telegram/people/flutter']);
      s.dispose();
    });

    test('a kind opened later is asked the same words, one already answered is not asked again', () async {
      final s = await ready();
      s.look('flutter', {'channels'});
      s.submit();
      await pumpEventQueue();
      s.look('flutter', {'channels', 'bots'});
      await pumpEventQueue();
      expect(api.asked, ['telegram/channels/flutter', 'telegram/bots/flutter']);
      s.dispose();
    });

    test(
      'no words: only the kinds with something popular are asked, and clearing the words brings them back',
      () async {
        final s = await ready();
        s.look('', {'channels', 'groups', 'feeds'});
        await pumpEventQueue();
        expect(api.asked..sort(), ['bluesky/feeds/', 'telegram/channels/']);
        api.asked.clear();
        s.look('x', {'channels', 'groups', 'feeds'});
        await pumpEventQueue();
        expect(api.asked, isEmpty);
        s.look('', {'channels', 'groups', 'feeds'});
        await pumpEventQueue();
        expect(api.asked, hasLength(2));
        s.dispose();
      },
    );

    test(
      'a network that may punish the account is never asked until the person agreed, and that is remembered',
      () async {
        var s = await ready();
        s.look('dana', {'people'});
        s.submit();
        await pumpEventQueue();
        expect(api.asked.where((a) => a.startsWith('twitter')), isEmpty);
        final x = s.sources.firstWhere((e) => e.platform == 'twitter');
        s.setOn(x, true);
        await pumpEventQueue();
        expect(api.asked.where((a) => a.startsWith('twitter')), isEmpty);
        s.setCareful(x, true);
        await pumpEventQueue();
        expect(api.asked, contains('twitter/people/dana'));
        s.dispose();
        s = NetworkSearch(deps.messengers!, api);
        await pumpEventQueue();
        expect(s.isCareful(x) && s.isOn(x), isTrue);
        s.dispose();
      },
    );

    test('a network turned off is not asked and its answers leave the page', () async {
      api.answers['telegram/channels'] = FindPage(hits: [channel('a', 'A')]);
      final s = await ready();
      s.look('a', {'channels'});
      s.submit();
      await pumpEventQueue();
      expect(s.hitsOf({'channels'}), hasLength(1));
      s.setOn(s.sources.first, false);
      expect(s.hitsOf({'channels'}), isEmpty);
      s.dispose();
    });

    test('a search with an allowance is priced first, and spent only when asked', () async {
      api.answers['telegram/posts/check'] = const FindPage(quota: FindQuota(total: 10, left: 4));
      api.answers['telegram/posts'] = FindPage(hits: [post('p1', 'hello')], quota: const FindQuota(total: 10, left: 3));
      final s = await ready();
      s.look('hello', {'posts'});
      s.submit();
      await pumpEventQueue();
      expect(api.asked.where((a) => a.startsWith('telegram')), ['telegram/posts/hello/check']);
      final slot = s.slotsOf({'posts'}).firstWhere((e) => e.source.platform == 'telegram');
      expect(slot.asked, isFalse);
      s.spend(slot);
      await pumpEventQueue();
      expect(slot.asked, isTrue);
      expect(slot.quota!.left, 3);
      expect(slot.hits, hasLength(1));
      s.dispose();
    });

    test('a hashtag costs nothing, so it is searched right away', () async {
      api.answers['telegram/posts/check'] = const FindPage(quota: FindQuota(free: true));
      final s = await ready();
      s.look('#dart', {'posts'});
      s.submit();
      await pumpEventQueue();
      expect(api.asked.where((a) => a.startsWith('telegram')), ['telegram/posts/#dart/check', 'telegram/posts/#dart']);
      s.dispose();
    });

    test('an allowance used up in the meantime answers with its price; nothing is paid by itself', () async {
      api.answers['telegram/posts/check'] = const FindPage(quota: FindQuota(total: 10, left: 1));
      api.answers['telegram/posts'] = const FindPage(quota: FindQuota(total: 10, left: 0, stars: 10));
      final s = await ready();
      s.look('hello', {'posts'});
      s.submit();
      await pumpEventQueue();
      final slot = s.slotsOf({'posts'}).firstWhere((e) => e.source.platform == 'telegram');
      s.spend(slot);
      await pumpEventQueue();
      expect(slot.asked, isFalse);
      expect(api.asked.where((a) => a.contains('pay')), isEmpty);
      s.dispose();
    });
  });

  group('what comes back', () {
    test('networks take turns, and one that fails or waits leaves the others standing', () async {
      api.answers['telegram/people'] = const FindPage(
        hits: [
          Found(kind: 'people', id: '1', title: 'T1'),
          Found(kind: 'people', id: '2', title: 'T2'),
        ],
      );
      api.answers['bluesky/people'] = const FindPage(
        hits: [Found(kind: 'people', id: '1', title: 'B1')],
      );
      api.answers['telegram/channels'] = const GatewayException('x', 'Broken');
      final s = await ready();
      s.look('d', {'people', 'channels'});
      s.submit();
      await pumpEventQueue();
      expect(
        [
          for (final f in s.hitsOf({'people'})) f.hit.title,
        ],
        ['T1', 'B1', 'T2'],
      );
      final failed = s.slotsOf({'channels'}).single;
      expect(failed.state, FindState.failed);
      expect(failed.error, 'Broken');
      api.answers['telegram/channels'] = FindPage(hits: [channel('a', 'A')]);
      s.retry(failed);
      await pumpEventQueue();
      expect(s.hitsOf({'channels'}), hasLength(1));
      s.dispose();
    });

    test('an answer to words that changed meanwhile is dropped', () async {
      final slow = Completer<FindPage>();
      api.answers['telegram/channels'] = slow.future;
      final s = await ready();
      s.look('old', {'channels'});
      s.submit();
      await pumpEventQueue();
      s.look('new', {'channels'});
      api.answers.clear();
      s.submit();
      slow.complete(FindPage(hits: [channel('a', 'A')]));
      await pumpEventQueue();
      expect(s.hitsOf({'channels'}), isEmpty);
      expect(s.busy, isFalse);
      s.dispose();
    });

    test('the next page joins the first without repeats', () async {
      api.answers['telegram/channels'] = FindPage(hits: [channel('a', 'A')], next: 'n1');
      api.answers['telegram/channels/n1'] = FindPage(hits: [channel('a', 'A'), channel('b', 'B')]);
      final s = await ready();
      s.look('x', {'channels'});
      s.submit();
      await pumpEventQueue();
      s.more(s.slotsOf({'channels'}).single);
      await pumpEventQueue();
      expect(
        [
          for (final f in s.hitsOf({'channels'})) f.hit.id,
        ],
        ['a', 'b'],
      );
      s.dispose();
    });

    test('Found reads what the node sends', () {
      final f = FindPage.fromJson({
        'hits': [
          {
            'kind': 'posts',
            'id': 'c5',
            'title': 'News',
            'open': 'peek',
            'views': 9,
            'message': {'id': '7', 'chat_id': 'x', 'body': 'hi', 'ts': 5},
            'warning': 'sensitive',
            'ad': 'tok',
          },
        ],
        'next': 'n',
        'quota': {'total': 10, 'left': 2, 'stars': 10},
      });
      expect(f.hits.single.message!.body, 'hi');
      expect(f.hits.single.sensitive && f.hits.single.sponsored, isTrue);
      expect((f.next, f.quota!.left, f.quota!.stars), ('n', 2, 10));
    });
  });

  test('chips, buttons and bars have the bundled Persian font to fall back on', () {
    for (final b in Brightness.values) {
      final t = AppTheme.fromPack(DefaultThemePacks.sky, b);
      expect(t.chipTheme.labelStyle?.fontFamilyFallback, contains('Vazirmatn'));
      expect(t.textTheme.labelLarge?.fontFamilyFallback, contains('Vazirmatn'));
      expect(t.appBarTheme.titleTextStyle?.fontFamilyFallback, contains('Vazirmatn'));
    }
  });

  group('the page', () {
    late ExploreSearchController c;

    Future<void> pump(WidgetTester t, {Size size = const Size(390, 1800)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async => (await ready()).dispose());
      c = ExploreSearchController(deps.service, messengers: deps.messengers, today: () => const []);
      final messengers = deps.messengers!;
      addTearDown(() async {
        c.dispose();
        messengers.dispose();
      });
      await t.pumpWidget(
        deps.wrap(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ListenableBuilder(
                  listenable: c,
                  builder: (_, _) => Column(
                    children: [
                      ExploreSearchHeader(controller: c),
                      ExploreResults(controller: c, onAsk: (_) {}),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump();
    }

    Future<void> type(WidgetTester t, String q, {bool enter = true}) async {
      await t.enterText(find.byKey(const ValueKey('explore-search-field')), q);
      if (enter) await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 50));
    }

    testWidgets('typing offers the networks, Enter asks them, and answers show by kind with their network', (t) async {
      api.answers['telegram/channels'] = FindPage(hits: [for (var i = 0; i < 5; i++) channel('ch$i', 'Channel $i')]);
      api.answers['bluesky/posts'] = FindPage(hits: [post('p1', 'Learning flutter today')]);
      api.answers['telegram/posts/check'] = const FindPage(quota: FindQuota(total: 10, left: 7));
      await pump(t);
      await type(t, 'flutter', enter: false);
      expect(api.asked, isEmpty);
      expect(find.byKey(const ValueKey('explore-search-networks')), findsOneWidget);
      expect(find.textContaining('No results'), findsNothing);
      await t.tap(find.byKey(const ValueKey('explore-search-networks')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Channel 2'), findsOneWidget);
      expect(find.text('Channel 3'), findsNothing); // three of a kind in the overview
      expect(find.textContaining('Learning', findRichText: true), findsOneWidget);
      expect(find.textContaining('7 of 10 free searches'), findsOneWidget);
      await t.tap(find.text('More').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(c.scope, ExploreScope.channels);
      expect(find.text('Channel 4'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the chats of the messengers are found by name beside Tooti’s own, and open', (t) async {
      api.chatList = [
        chatOf(title: 'Maya Tehran', activity: DateTime(2026, 3, 5).millisecondsSinceEpoch),
        chatOf(id: 'chat2', title: 'Someone else'),
      ];
      await pump(t);
      await type(t, 'maya', enter: false);
      expect(find.text('Maya Tehran'), findsOneWidget);
      expect(find.text('Maya Chen'), findsWidgets, reason: 'Tooti’s own chat');
      expect(find.text('Someone else'), findsNothing);
      expect(api.asked, isEmpty);
      await t.tap(find.text('Maya Tehran'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(BridgedRoomPage), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets(
      'a network without a search says it looked at recent messages only, and an answer opens its chat at the message',
      (t) async {
        api.platformList = [
          findPlatform('whatsapp', 'WhatsApp', const [FindOffer(kind: 'messages', scope: 'mine', recent: true)]),
        ];
        api.long = [for (var i = 0; i < 90; i++) msg('m$i', 'message number $i', ts: 1000 + i)];
        api.answers['whatsapp/messages'] = FindPage(
          hits: [
            Found(
              kind: 'messages',
              id: 'chat1',
              chatId: 'chat1',
              title: 'Dana',
              where: 'Dana',
              open: 'chat',
              message: api.long[10],
            ),
          ],
        );
        await pump(t, size: const Size(390, 900));
        await type(t, 'number');
        c.setScope(ExploreScope.chats);
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('find-recent-note')), findsOneWidget);
        await t.ensureVisible(find.textContaining('message number 10', findRichText: true).first);
        await t.tap(find.textContaining('message number 10', findRichText: true).first);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        await t.tap(find.byKey(const ValueKey('found-open-chat')));
        await t.pumpAndSettle();
        expect(
          find
              .descendant(
                of: find.byType(BridgedRoomPage),
                matching: find.textContaining('message number 10', findRichText: true),
              )
              .hitTestable(),
          findsOneWidget,
        );
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets('a channel is looked at first: no read mark, no composer, a Join button; joining opens it for real', (
      t,
    ) async {
      final chat = const BridgedChat(id: 'ch1', platform: 'telegram', title: 'Flutter news', kind: 'channel');
      api.answers['telegram/channels'] = FindPage(hits: [channel('c77', 'Flutter news')]);
      api.peeks['c77'] = FoundPeek(chat: chat, canJoin: true, canRead: true);
      api.messages['ch1'] = [msg('m1', 'Version 4 is out', chat: 'ch1')];
      api.joins['c77'] = 'ch1';
      api.onJoin = (_) => api.chatList = [...api.chatList, chat];
      await pump(t, size: const Size(390, 1600));
      await type(t, 'flutter');
      await t.tap(find.text('Flutter news'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(BridgedRoomPage), findsOneWidget);
      expect(find.text('Join channel'), findsOneWidget);
      expect(api.readMarks, isEmpty);
      expect(deps.messengers!.chats.any((c) => c.id == 'ch1'), isFalse);
      await t.tap(find.byKey(const ValueKey('join-found-chat')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(api.joined, [
        'c77',
      ], reason: 'the network knows it by the id it was found with, not by the id of the chat in Tooti');
      expect(find.text('Join channel'), findsNothing);
      expect(deps.messengers!.visitOf('ch1'), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('leaving without joining forgets the channel, on the device too', (t) async {
      api.answers['telegram/channels'] = FindPage(hits: [channel('ch1', 'Flutter news')]);
      api.peeks['@ch1'] = const FoundPeek(
        chat: BridgedChat(id: 'ch1', platform: 'telegram', title: 'Flutter news', kind: 'channel'),
        canJoin: true,
        canRead: true,
      );
      await pump(t);
      await type(t, 'flutter');
      await t.tap(find.text('Flutter news')); // the id is no longer known: its public name finds it
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      Navigator.of(t.element(find.byType(BridgedRoomPage))).pop();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(deps.messengers!.chat('ch1'), isNull);
      expect(api.forgotten, ['ch1']);
    });

    testWidgets('a paid answer says so and is reported once seen; a scam is asked about', (t) async {
      api.answers['telegram/channels'] = FindPage(hits: [channel('ad1', 'Buy now', ad: 'tok')]);
      api.answers['telegram/people'] = const FindPage(
        hits: [Found(kind: 'people', id: 'u1', title: 'Support', open: 'start', warning: 'scam')],
      );
      await pump(t);
      await type(t, 'buy');
      expect(find.text('Sponsored'), findsOneWidget);
      await t.pump();
      expect(api.sponsored, ['tok:view']);
      await t.tap(find.text('Support'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Marked as a scam'), findsOneWidget);
      await t.tap(find.text('Go back'));
      await t.pumpAndSettle();
      expect(api.started, isEmpty);
    });

    testWidgets('a sensitive picture stays covered until asked for', (t) async {
      api.answers['bluesky/posts'] = FindPage(
        hits: [
          post(
            'p1',
            'look',
            warning: 'sensitive',
            media: const BridgedMedia(
              url: 'media/x',
              mime: 'image/png',
              name: 'x',
              size: 1,
              width: 10,
              height: 10,
              durationMs: 0,
            ),
          ),
        ],
      );
      await pump(t);
      await type(t, 'cats');
      c.setScope(ExploreScope.posts);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byIcon(AppIcons.eyeOff), findsOneWidget);
      await t.tap(find.textContaining('look', findRichText: true));
      await t.pumpAndSettle();
      expect(find.text('Show it'), findsOneWidget);
      expect(find.text('Open on Bluesky'), findsOneWidget);
    });

    testWidgets('paying Stars takes a yes to that price', (t) async {
      api.answers['telegram/posts/check'] = const FindPage(quota: FindQuota(total: 10, left: 0, stars: 10));
      await pump(t);
      await type(t, 'news');
      c.setScope(ExploreScope.posts);
      await t.pump(const Duration(milliseconds: 50));
      await t.tap(find.byKey(const ValueKey('find-spend')));
      await t.pumpAndSettle();
      expect(api.asked.where((a) => a.contains('pay')), isEmpty);
      await t.tap(find.text('Pay 10 Stars'));
      await t.pumpAndSettle();
      expect(api.asked, contains('telegram/posts/news/pay:10'));
    });

    testWidgets('messages kept on the device show while typing, and open their chat', (t) async {
      api.keptMessages = [
        KeptMessage('chat1', msg('m1', 'the invoice is late')),
        KeptMessage('gone', msg('m2', 'invoice', chat: 'gone')),
      ];
      await pump(t);
      await type(t, 'invoice', enter: false);
      expect(find.textContaining('is late', findRichText: true), findsOneWidget);
      expect(api.asked, isEmpty);
    });

    testWidgets('nothing anywhere is said once every network answered; a network that failed says why', (t) async {
      api.answers['telegram/channels'] = const GatewayException('x', 'Broken');
      await pump(t);
      c.setScope(ExploreScope.channels);
      await type(t, 'zzz');
      expect(find.text('Telegram: Broken'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      api.answers.clear();
      await t.tap(find.text('Try again'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Nothing in Channels'), findsOneWidget);
    });

    testWidgets('tapping a risky network asks first', (t) async {
      await pump(t);
      await type(t, 'dana', enter: false);
      await t.tap(find.byTooltip('Where to search'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('find-source-twitter|l-twitter')));
      await t.pumpAndSettle();
      expect(find.text('Search X from here?'), findsOneWidget);
      await t.tap(find.text('Leave it off'));
      await t.pumpAndSettle();
      expect(c.network!.isOn(c.network!.sources.last), isFalse);
      expect(
        find.text('May get your account limited', findRichText: true).evaluate().isNotEmpty ||
            find.textContaining('May get your account limited').evaluate().isNotEmpty,
        isTrue,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('without a network to search, nothing is offered to be asked', (t) async {
      api.platformList = [];
      api.chatList = [];
      await pump(t);
      await type(t, 'x');
      expect(find.byKey(const ValueKey('explore-search-networks')), findsNothing);
      expect(find.byTooltip('Where to search'), findsNothing);
    });
  });
}
