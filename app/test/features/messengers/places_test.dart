import 'dart:async';

import 'package:buddy/src/app/router.dart';
import 'package:buddy/src/core/utils/merge_feeds.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/domain/models/found_at.dart';
import 'package:buddy/src/domain/models/gateway_exception.dart';
import 'package:buddy/src/domain/models/messenger_find.dart';
import 'package:buddy/src/domain/models/messenger_group.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/explore/presentation/explore_landing.dart';
import 'package:buddy/src/features/explore/presentation/explore_results.dart';
import 'package:buddy/src/features/explore/presentation/explore_search.dart';
import 'package:buddy/src/features/feed/presentation/followed_posts.dart';
import 'package:buddy/src/features/feed/presentation/following_page.dart';
import 'package:buddy/src/features/messengers/data/place_reads.dart';
import 'package:buddy/src/features/messengers/data/stories_seen.dart';
import 'package:buddy/src/features/messengers/presentation/found/found_actions.dart';
import 'package:buddy/src/features/messengers/presentation/found/found_comments.dart';
import 'package:buddy/src/features/messengers/presentation/found/found_list.dart';
import 'package:buddy/src/features/messengers/presentation/found/found_tile.dart';
import 'package:buddy/src/features/messengers/presentation/found/picture_post.dart';
import 'package:buddy/src/features/messengers/presentation/found/place_actions.dart';
import 'package:buddy/src/features/messengers/presentation/profile/chat_profile.dart';
import 'package:buddy/src/features/messengers/presentation/profile/found_profile.dart';
import 'package:buddy/src/features/messengers/presentation/reels/reel_view.dart';
import 'package:buddy/src/features/messengers/presentation/reels/reels_page.dart';
import 'package:buddy/src/features/messengers/presentation/stories/stories_row.dart';
import 'package:buddy/src/features/messengers/presentation/stories/story_viewer.dart';
import 'package:buddy/src/shared/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_app.dart';
import '../explore/fake_finder.dart';
import 'fakes.dart' show chatOf;
import 'themed.dart';

const allPlaces = ['feed', 'stories', 'explore', 'reels', 'me'];
const pictureFinds = [FindOffer(kind: 'people', public: true), FindOffer(kind: 'posts', public: true, discover: true)];

BridgedMedia photo(String id) => BridgedMedia(url: 'media/$id', mime: 'image/jpeg', width: 4, height: 5);
BridgedMedia clip(String id) =>
    BridgedMedia(url: 'media/$id', thumb: 'media/$id-still', mime: 'video/mp4', width: 9, height: 16, durationMs: 9000);

Found shot(
  String key, {
  String text = '',
  int ts = 1700000000000,
  List<BridgedMedia>? medias,
  int replies = 2,
  List<String> did = const [],
  String author = 'user:7',
}) {
  final all = medias ?? [photo(key)];
  return Found(
    kind: 'posts',
    id: 'post:$key',
    title: 'Ann',
    handle: 'ann',
    author: author,
    open: 'page',
    url: 'https://www.instagram.com/p/$key/',
    likes: 3,
    replies: replies,
    can: const ['like', 'save', 'reply'],
    did: did,
    album: all.length > 1 ? all : const [],
    message: BridgedMessage(
      id: 'post:$key',
      chatId: '',
      sender: const BridgedSender(id: 'user:7', name: 'Ann'),
      kind: all.first.isVideo ? 'video' : 'image',
      body: text,
      ts: ts,
      media: all.first,
    ),
  );
}

Found ring(String id, String name, {bool fresh = true, int at = 5000}) =>
    Found(kind: 'stories', id: 'story:$id', title: name, author: 'user:$id', fresh: fresh, at: at, open: 'page');

Found told(String id, int ts) => Found(
  kind: 'stories',
  id: 'told:$id',
  title: '',
  message: BridgedMessage(
    id: id,
    chatId: '',
    sender: const BridgedSender(id: 'user:1', name: 'Ann'),
    kind: 'image',
    body: '',
    ts: ts,
    media: photo(id),
  ),
);

/// Remembers which chats were opened.
class _Routes extends AppRouter {
  const _Routes(this.opened);
  final List<String> opened;

  @override
  Future<void> openChat(BuildContext context, ChatSummary chat) async => opened.add(chat.roomId);
}

void main() {
  late FakeFinderApi api;
  late TestApp deps;
  late MessengerRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = FakeFinderApi()..platformList = [findPlatform('instagram', 'Instagram', pictureFinds, places: allPlaces)];
  });

  Future<void> start(WidgetTester t, Widget child, {Size size = const Size(390, 800)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      deps = fakeDeps(messenger: api);
      repo = deps.messengers!;
      await repo.init();
      await pumpEventQueue();
    });
    addTearDown(() => repo.dispose());
    await t.pumpWidget(deps.wrap(MaterialApp(home: Scaffold(body: child))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  FindSource source([String platform = 'instagram']) =>
      deps.read(placeSourcesProvider('feed')).firstWhere((s) => s.platform == platform);

  group('several lists in one', () {
    test('the newest goes first and nobody is passed by a page that is still to come', () {
      DateTime at(int n) => DateTime.fromMillisecondsSinceEpoch(n);
      final all = mergeFeeds<int>([
        (items: [9, 4], more: true),
        (items: [8, 7, 3], more: false),
      ], when: at);
      expect(all.items, [9, 8, 7, 4]);
      expect(all.wanted, {0});
    });

    test('without dates they take turns, and an empty one holds nobody up', () {
      final all = mergeFeeds<String>([
        (items: ['a1', 'a2', 'a3'], more: false),
        (items: ['b1'], more: false),
        (items: const [], more: false),
      ]);
      expect(all.items, ['a1', 'b1', 'a2', 'a3']);
      expect(all.wanted, isEmpty);
    });
  });

  group('stories', () {
    testWidgets('the row asks once, leads with what is new, and says so', (t) async {
      api.pages['place:stories'] = FoundPage(hits: [ring('1', 'Old', fresh: false), ring('2', 'New')]);
      await start(t, const StoriesRow());
      await settle(t);
      expect(api.paged, ['instagram:place:stories']);
      expect(t.getTopLeft(find.text('New')).dx < t.getTopLeft(find.text('Old')).dx, isTrue);
      expect(find.bySemanticsLabel('New stories of New'), findsOneWidget);
      expect(find.bySemanticsLabel('Stories of Old'), findsOneWidget);
    });

    testWidgets('without stories, or without a network that has them, there is no row and nothing is asked', (t) async {
      api.platformList = [findPlatform('telegram', 'Telegram', telegramFinds)];
      await start(t, const StoriesRow());
      await settle(t);
      expect(api.paged, isEmpty);
      expect(find.byKey(const ValueKey('stories')), findsNothing);
      expect(t.getSize(find.byType(StoriesRow)).height, 0);
    });

    testWidgets('they are told one after the other and one person after the other; what was seen is remembered here', (
      t,
    ) async {
      api.pages['place:stories'] = FoundPage(hits: [ring('1', 'Ann'), ring('2', 'Bob')]);
      api.pages['story:1'] = FoundPage(hits: [told('a', 4000), told('b', 5000)]);
      api.pages['story:2'] = FoundPage(hits: [told('c', 5000)]);
      await start(t, const StoriesRow());
      await settle(t);
      await t.tap(find.text('Ann'));
      await settle(t);
      expect(find.byType(StoryViewer), findsOneWidget);
      expect(find.byKey(const ValueKey('told:a')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-next')));
      await settle(t);
      expect(find.byKey(const ValueKey('told:b')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-back')));
      await settle(t);
      expect(find.byKey(const ValueKey('told:a')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-next')));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('story-next')));
      await settle(t);
      await settle(t);
      expect(find.byKey(const ValueKey('told:c')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-next')).last);
      await settle(t);
      expect(find.byType(StoryViewer), findsNothing);
      expect(find.bySemanticsLabel('Stories of Ann'), findsOneWidget);
      // No network hears of it.
      expect(api.acts, isEmpty);
      expect((await SharedPreferences.getInstance()).getKeys().any((k) => k.startsWith('buddy.stories.seen')), isTrue);
      expect(t.takeException(), isNull);
    });

    testWidgets('it starts at the first one that was not seen, and one that is gone says so', (t) async {
      api.pages['place:stories'] = FoundPage(hits: [ring('1', 'Ann'), ring('2', 'Bob')]);
      api.pages['story:1'] = FoundPage(hits: [told('a', 4000), told('b', 5000)]);
      api.pages['story:2'] = const FoundPage();
      await start(t, const StoriesRow());
      await settle(t);
      final ann = FoundAt(source(), ring('1', 'Ann'));
      await deps.read(storiesSeenProvider.notifier).saw(ann, 4000);
      await settle(t);
      await t.tap(find.text('Ann'));
      await settle(t);
      expect(find.byKey(const ValueKey('told:b')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-next')));
      await settle(t);
      await settle(t);
      expect(find.text('These stories are gone.'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(t);
      expect(find.byType(StoryViewer), findsNothing);
    });

    group('of a messenger,', () {
      Found tellerOf(String id, String name, {bool fresh = true, String chat = ''}) => Found(
        kind: 'stories',
        id: 'story:$id',
        title: name,
        author: id,
        chatId: chat,
        fresh: fresh,
        at: 5000,
        open: 'page',
      );
      Found item(String id, int ts, {required bool fresh}) {
        final h = told(id, ts);
        return Found(kind: h.kind, id: h.id, title: '', message: h.message, fresh: fresh);
      }

      setUp(() {
        api
          ..platformList = [
            findPlatform('instagram', 'Instagram', pictureFinds, places: allPlaces),
            findPlatform('telegram', 'Telegram', telegramFinds, places: const ['stories']),
          ]
          ..chatList = [chatOf(id: 'chat7', title: 'Sara')];
      });

      testWidgets('they stand in the same row, and more are read before its end', (t) async {
        api.onPage = (platform, target, cursor) => switch ((platform, cursor)) {
          ('instagram', _) => FoundPage(hits: [ring('1', 'Ann')]),
          (_, '') => FoundPage(hits: [tellerOf('u7', 'Sara')], next: 's1'),
          _ => FoundPage(hits: [tellerOf('u8', 'Tom')]),
        };
        await start(t, const StoriesRow());
        await settle(t);
        await settle(t);
        for (final name in ['Ann', 'Sara', 'Tom']) {
          expect(find.text(name), findsOneWidget);
        }
        expect(api.paged.where((p) => p.startsWith('telegram')).length, 2);
      });

      testWidgets('what was seen in its own app is not told again first, and a name leads to the chat', (t) async {
        api.onPage = (platform, target, cursor) => switch (target) {
          'place:stories' => FoundPage(hits: [if (platform == 'telegram') tellerOf('u7', 'Sara', chat: 'chat7')]),
          _ => FoundPage(hits: [item('a', 4000, fresh: false), item('b', 5000, fresh: true)]),
        };
        await start(t, const StoriesRow());
        await settle(t);
        await t.tap(find.text('Sara'));
        await settle(t);
        expect(find.byKey(const ValueKey('told:b')), findsOneWidget);
        final opened = <String>[];
        AppRoutes.current = _Routes(opened);
        addTearDown(() => AppRoutes.current = const AppRouter());
        await t.tap(find.byKey(const ValueKey('story-owner')));
        await settle(t);
        expect(find.byType(StoryViewer), findsNothing);
        expect(opened, ['chat7']);
      });

      testWidgets('they are on the profile too: a ring for today, and the ones that are kept', (t) async {
        api
          ..profiles['chat7|'] = BridgedProfile(
            chatId: 'chat7',
            platform: 'telegram',
            name: 'Sara',
            rich: true,
            stories: [
              tellerOf('u7', 'Sara'),
              const Found(kind: 'stories', id: 'story:kept:u7', title: '', open: 'page'),
              const Found(kind: 'stories', id: 'story:album:u7:3', title: 'Trips', open: 'page'),
            ],
          )
          ..onPage = (_, target, _) => FoundPage(hits: [told(target, 5000)]);
        late BuildContext page;
        await start(
          t,
          Builder(
            builder: (context) {
              page = context;
              return const SizedBox();
            },
          ),
        );
        unawaited(openChatProfile(page, repo: repo, api: api, chatId: 'chat7'));
        await settle(t);
        await settle(t);
        expect(find.bySemanticsLabel('New stories of Sara'), findsOneWidget);
        expect(find.text('Stories'), findsOneWidget);
        expect(find.text('Trips'), findsOneWidget);
        await t.tap(find.text('Trips'));
        await settle(t);
        expect(find.byKey(const ValueKey('told:story:album:u7:3')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('story-close')));
        await settle(t);
        await t.tap(find.byKey(const ValueKey('profile-today')));
        await settle(t);
        expect(find.byKey(const ValueKey('told:story:u7')), findsOneWidget);
        // Their page is right below.
        await t.tap(find.byKey(const ValueKey('story-owner')));
        await settle(t);
        expect(find.byType(StoryViewer), findsNothing);
        expect(find.text('Trips'), findsOneWidget);
        expect(find.bySemanticsLabel('Stories of Sara'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    });

    testWidgets('pulling the page down closes it', (t) async {
      api.pages['place:stories'] = FoundPage(hits: [ring('1', 'Ann')]);
      api.pages['story:1'] = FoundPage(hits: [told('a', 4000)]);
      await start(t, const StoriesRow());
      await settle(t);
      await t.tap(find.text('Ann'));
      await settle(t);
      await t.drag(find.byType(StoryViewer), const Offset(0, 300));
      await settle(t);
      expect(find.byType(StoryViewer), findsNothing);
    });
  });

  group('reels', () {
    testWidgets('the reels of every network that has them take turns, and more come before the last', (t) async {
      api.platformList = [
        findPlatform('instagram', 'Instagram', pictureFinds, places: allPlaces),
        findPlatform('tiktok', 'TikTok', const [], places: const ['reels']),
      ];
      var asked = 0;
      api.onPage = (platform, target, cursor) {
        if (target != 'place:reels') return null;
        asked++;
        return FoundPage(
          hits: [
            for (var i = 0; i < 3; i++)
              shot('$platform$cursor$i', medias: [clip('$platform$cursor$i')], text: '$platform $i'),
            // What is no video is not one of them.
            shot('$platform-still'),
          ],
          next: cursor.isEmpty ? 'n' : '',
        );
      };
      await start(t, Builder(builder: (context) => _Open((actions) => unawaited(openReels(context, actions)))));
      await t.tap(find.text('open'));
      await settle(t);
      expect(asked, 2);
      final seen = <String>[];
      for (var i = 0; i < 4; i++) {
        seen.add(t.widget<ReelView>(find.byType(ReelView).first).found.source.platform);
        await t.fling(find.byKey(const ValueKey('reels')), const Offset(0, -500), 2000);
        await settle(t);
      }
      expect(seen.toSet(), {'instagram', 'tiktok'});
      expect(asked, greaterThan(2));
      expect(t.takeException(), isNull);
    });

    testWidgets('one is liked and talked about without leaving it', (t) async {
      final reel = shot('r', medias: [clip('r')], text: 'Look');
      api.pages['place:reels'] = FoundPage(hits: [reel]);
      api.pages['post:r'] = FoundPage(about: reel, hits: [_comment('c1', 'So good')]);
      await start(t, Builder(builder: (context) => _Open((actions) => unawaited(openReels(context, actions)))));
      await t.tap(find.text('open'));
      await settle(t);
      await t.tap(find.bySemanticsLabel(RegExp('^Like')).first);
      await settle(t);
      expect(api.acts, ['like:post:r']);
      await t.tap(find.bySemanticsLabel(RegExp('^Comments')).first);
      await settle(t);
      expect(find.text('So good', findRichText: true), findsOneWidget);
      expect(find.byType(ReelsPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('one that could not be read says why and is asked for again', (t) async {
      api.pages['place:reels'] = const GatewayException('x', 'Broken');
      await start(t, Builder(builder: (context) => _Open((actions) => unawaited(openReels(context, actions)))));
      await t.tap(find.text('open'));
      await settle(t);
      expect(find.text('Broken'), findsOneWidget);
      api.pages['place:reels'] = FoundPage(
        hits: [
          shot('r', medias: [clip('r')]),
        ],
      );
      await t.tap(find.byType(TextButton));
      await settle(t);
      expect(find.byType(ReelView), findsOneWidget);
    });
  });

  group('the posts of those one follows', () {
    testWidgets('are one list of cards, with a tab for each network', (t) async {
      api.pages['place:feed'] = FoundPage(
        hits: [
          shot('p1', text: 'A picture'),
          shot('p2', medias: [photo('x'), photo('y')]),
        ],
      );
      await start(t, const FollowingPage(), size: const Size(390, 2400));
      await settle(t);
      expect(find.byType(PicturePost), findsNWidgets(2));
      expect(find.text('Instagram'), findsOneWidget);
      // The heart, and the ribbon that keeps it.
      await t.tap(find.byKey(const ValueKey('found-like-post:p1')));
      await t.tap(find.byKey(const ValueKey('found-save-post:p1')));
      await settle(t);
      expect(api.acts, ['like:post:p1', 'save:post:p1']);
      await t.tap(find.text('Decillion'));
      await settle(t);
      expect(find.byType(PicturePost), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('fill the panel beside a chat, however wide the window is', (t) async {
      api.pages['place:feed'] = FoundPage(hits: [shot('p1')]);
      const panel = Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 560, child: FollowingPage()),
      );
      await start(t, panel, size: const Size(1600, 1200));
      await settle(t);
      expect(t.getSize(find.byType(PicturePost)).width, greaterThan(500));
      expect(t.takeException(), isNull);
    });

    testWidgets('two taps on a picture like it, and never take it back', (t) async {
      api.pages['place:feed'] = FoundPage(hits: [shot('p1')]);
      await start(t, const FollowingPage(), size: const Size(390, 1200));
      await settle(t);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byType(PostPictures));
        await t.pump(const Duration(milliseconds: 60));
        await t.tap(find.byType(PostPictures));
        await settle(t);
        await settle(t);
      }
      expect(api.acts, ['like:post:p1']);
    });

    testWidgets('a network that fails says so above the others, and is asked again', (t) async {
      api.pages['place:feed'] = const GatewayException('x', 'Broken');
      await start(t, const FollowingPage(), size: const Size(390, 1200));
      await settle(t);
      expect(find.text('The posts of Instagram did not load'), findsOneWidget);
      api.pages['place:feed'] = FoundPage(hits: [shot('p1')]);
      await t.tap(find.text('Try again'));
      await settle(t);
      expect(find.byType(PicturePost), findsOneWidget);
    });

    testWidgets('a page that is not on screen asks no network', (t) async {
      api.pages['place:feed'] = FoundPage(hits: [shot('p1')]);
      await start(t, SingleChildScrollView(child: FollowedPreview(onMore: () {}, shown: false)));
      await settle(t);
      expect(api.paged, isEmpty);
    });
  });

  group('Explore', () {
    late ExploreSearchController search;
    Future<void> page(WidgetTester t, Widget Function() child) async {
      t.view.physicalSize = const Size(390, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        deps = fakeDeps(messenger: api);
        repo = deps.messengers!;
        await repo.init();
        await pumpEventQueue();
        search = ExploreSearchController(deps.service, messengers: repo, today: () => const []);
      });
      addTearDown(() => repo.dispose());
      addTearDown(() => search.dispose());
      await t.pumpWidget(
        deps.wrap(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ListenableBuilder(listenable: search, builder: (_, _) => child()),
              ),
            ),
          ),
        ),
      );
      await settle(t);
    }

    testWidgets('shows the posts of those one follows under the places to go, reels among them', (t) async {
      api.pages['place:feed'] = FoundPage(hits: [for (var i = 0; i < 6; i++) shot('$i', ts: 1700000000000 - i)]);
      api.pages['place:reels'] = FoundPage(
        hits: [
          shot('r', medias: [clip('r')]),
        ],
      );
      await page(
        t,
        () => ExploreLanding(
          search: search,
          followed: FollowedPreview(onMore: () {}),
        ),
      );
      // Decillion's own post is one of them.
      expect(find.byType(FollowedPostCard), findsNWidgets(4));
      expect(find.byType(PicturePost), findsNWidgets(3));
      expect(find.byKey(const ValueKey('followed-all')), findsOneWidget);
      // Reels are asked for once their page opens.
      expect(api.paged, ['instagram:place:feed']);
      await t.tap(find.byKey(const ValueKey('explore-reels')));
      await settle(t);
      expect(find.byType(ReelView), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the tab of posts opens with what the network suggests, as pictures, and one opens here', (t) async {
      api.answers['instagram/posts'] = FindPage(hits: [for (var i = 0; i < 5; i++) shot('$i')]);
      api.pages['post:0'] = FoundPage(about: shot('0', text: 'Bread'));
      await page(t, () => ExploreResults(controller: search, onAsk: (_) {}));
      search.setScope(ExploreScope.posts);
      await settle(t);
      expect(api.asked, ['instagram/posts/']);
      expect(find.byType(FoundTile), findsNWidgets(5));
      await t.tap(find.byType(FoundTile).first);
      await settle(t);
      expect(find.byType(PicturePostPage), findsOneWidget);
      expect(find.text('Bread', findRichText: true), findsOneWidget);
    });
  });

  group('someone of a network of pictures', () {
    Future<void> open(WidgetTester t, Found f) async {
      await start(t, _Open((_) {}), size: const Size(390, 1400));
      final actions = deps.container.listen(placeActionsProvider, (_, _) {}).read()!;
      final at = t.element(find.text('open'));
      unawaited(actions.openPage(at, FoundAt(source(), f)));
      await settle(t);
    }

    const ann = Found(
      kind: 'people',
      id: 'user:7',
      title: 'Ann Lee',
      handle: 'ann',
      text: 'I bake.',
      open: 'page',
      can: ['follow'],
      url: 'https://www.instagram.com/ann/',
    );

    testWidgets('has the profile everyone has: numbers, kept stories, their words, and their pictures in a grid', (
      t,
    ) async {
      api.pages['user:7'] = FoundPage(
        about: ann,
        facts: const [('posts', 40), ('followers', 1200), ('following', 5)],
        tab: 'posts',
        message: 'start',
        stories: [
          ring('7', 'ann'),
          const Found(kind: 'stories', id: 'story:highlight:9', title: 'Travel', open: 'page'),
        ],
        hits: [
          for (var i = 0; i < 5; i++) shot('$i'),
          shot('v', medias: [clip('v')]),
        ],
      );
      api.pages['story:highlight:9'] = FoundPage(hits: [told('t', 1000)]);
      api.pages['post:0'] = FoundPage(about: shot('0', text: 'Bread'));
      await open(t, ann);
      expect(find.byType(FoundProfilePage), findsOneWidget);
      expect(find.text('1.2K'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-today')), findsOneWidget);
      expect(find.byType(FoundTile), findsNWidgets(6));
      expect(find.text('0:09'), findsOneWidget);
      await t.tap(find.text('Follow'));
      await settle(t);
      expect(find.text('Following'), findsOneWidget);
      await t.tap(find.text('Travel'));
      await settle(t);
      expect(find.byType(StoryViewer), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('story-close')));
      await settle(t);
      await t.tap(find.byType(FoundTile).first);
      await settle(t);
      expect(find.byType(PicturePostPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('one who is private says so, and is asked to let the person in', (t) async {
      const closed = Found(
        kind: 'people',
        id: 'user:8',
        title: 'Bob',
        handle: 'bob',
        private: true,
        open: 'page',
        can: ['follow'],
      );
      api.pages['user:8'] = const FoundPage(about: closed, note: 'private', tab: 'posts');
      await open(t, closed);
      expect(find.textContaining('This account is private'), findsOneWidget);
      expect(find.byType(FoundFoot), findsNothing);
      await t.tap(find.text('Follow'));
      await settle(t);
      expect(find.text('Requested'), findsOneWidget);
    });
  });
}

Found _comment(String id, String text) => Found(
  kind: 'comments',
  id: 'comment:r:$id',
  title: 'Bob',
  handle: 'bob',
  author: 'user:8',
  can: const ['like', 'reply'],
  message: BridgedMessage(
    id: id,
    chatId: '',
    sender: const BridgedSender(id: 'user:8', name: 'Bob'),
    kind: 'text',
    body: text,
    ts: 1700000000000,
  ),
);

/// A page with one button, which has the actions of places.
class _Open extends ConsumerWidget {
  const _Open(this.go);
  final void Function(FoundActions actions) go;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(placeActionsProvider);
    return Center(
      child: TextButton(onPressed: actions == null ? null : () => go(actions), child: const Text('open')),
    );
  }
}
