import 'package:buddy/src/core/l10n/l10n.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/domain/models/gateway_exception.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_find.dart';
import 'package:buddy/src/domain/models/messenger_group.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:buddy/src/features/messengers/presentation/chat_search_screen.dart';
import 'package:buddy/src/features/messengers/presentation/profile/chat_profile.dart';
import 'package:buddy/src/features/messengers/presentation/profile/group_profile.dart';
import 'package:buddy/src/shared/profile/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../explore/fake_finder.dart';
import 'fakes.dart';
import 'themed.dart';

/// Searching inside one chat, going to a message, and finding a member of a group.
void main() {
  late FakeFinderApi api;
  late MessengerRepository repo;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = FakeFinderApi()..chatList = [chatOf()];
  });

  Future<void> open(WidgetTester t, {double height = 900}) async {
    t.view.physicalSize = Size(420, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final deps = fakeDeps(messenger: api);
    repo = deps.messengers!;
    await repo.init();
    await t.pumpWidget(
      deps.wrap(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'WhatsApp'),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  Future<void> openSearch(WidgetTester t, String words) async {
    await t.tap(find.byIcon(AppIcons.more).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Search'));
    await t.pumpAndSettle();
    await t.enterText(find.descendant(of: find.byType(ChatSearchScreen), matching: find.byType(TextField)), words);
    await t.pump();
  }

  List<BridgedMessage> many(int n) => [for (var i = 0; i < n; i++) msg('m$i', 'message number $i', ts: 1000 + i)];

  testWidgets(
    'typing looks through what the chat holds; the network is asked on search, and a scan goes on on demand',
    (t) async {
      api.messages['chat1'] = [msg('a', 'The invoice is here', ts: 50000), msg('b', 'thanks', ts: 60000)];
      api.matches['chat1/invoice'] = ChatMatches(
        messages: [msg('a', 'The invoice is here', ts: 50000), msg('old', 'Old invoice', ts: 4000)],
        next: 'h:x',
        until: 3000,
      );
      api.matches['chat1/invoice/h:x'] = ChatMatches(messages: [msg('older', 'Oldest invoice', ts: 100)]);
      await open(t);
      await openSearch(t, 'invoice');
      expect(find.byKey(const ValueKey('chat-hit-a')), findsOneWidget);
      expect(api.searched, isEmpty, reason: 'nothing leaves the device while typing');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('chat-hit-a')), findsOneWidget, reason: 'one row for a message both have');
      expect(find.byKey(const ValueKey('chat-hit-old')), findsOneWidget);
      expect(find.textContaining('Looked back to'), findsOneWidget);
      await t.tap(find.text('Search older messages'));
      await t.pumpAndSettle();
      expect(api.searched, ['chat1/invoice', 'chat1/invoice/h:x']);
      expect(find.byKey(const ValueKey('chat-hit-older')), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-search-more')), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a search that failed says why and can be tried again; one with nothing says so', (t) async {
    api.matches['chat1/tea'] = const GatewayException('slow', 'The network is slow.');
    await open(t);
    await openSearch(t, 'tea');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('The network is slow.'), findsOneWidget);
    api.matches.clear();
    await t.tap(find.byKey(const ValueKey('chat-search-more')));
    await t.pumpAndSettle();
    expect(find.textContaining('No messages with'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a tap on an old message reads the chat back to it and shows it', (t) async {
    api.long = many(300);
    api.matches['chat1/120'] = ChatMatches(messages: [api.long[120]]);
    await open(t);
    expect(find.textContaining('message number 299', findRichText: true).hitTestable(), findsOneWidget);
    await openSearch(t, '120');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('chat-hit-m120')));
    await t.pumpAndSettle();
    expect(find.textContaining('message number 120', findRichText: true).hitTestable(), findsOneWidget);
    expect(find.textContaining('message number 299', findRichText: true).hitTestable(), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a chat opened from a search answer opens at that message', (t) async {
    api.long = many(120);
    final deps = fakeDeps(messenger: api);
    repo = deps.messengers!;
    await repo.init();
    repo.goTo('chat1', api.long[30]);
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      deps.wrap(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'Telegram'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('message number 30', findRichText: true).hitTestable(), findsOneWidget);
    expect(repo.takeGoTo('chat1'), isNull, reason: 'only once');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a message too far back is shown by itself, and the chat stays as it was', (t) async {
    api.long = many(2000);
    await open(t);
    final before = repo.messagesOf('chat1').length;
    expect(await repo.loadUntil('chat1', api.long[3]), isFalse);
    expect(api.reads, 11, reason: 'the first page and ten more');
    expect(repo.messagesOf('chat1').length, before);
    api.reads = 0;
    expect(await repo.loadUntil('chat1', msg('gone', 'deleted', ts: 2990)), isFalse);
    expect(api.reads, 0, reason: 'the chat is already read past its time');
    api.matches['chat1/far'] = ChatMatches(messages: [msg('m1', 'a far away message', ts: 1001)]);
    await openSearch(t, 'far');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('chat-hit-m1')));
    await t.pumpAndSettle();
    expect(find.textContaining('too far back'), findsOneWidget);
    expect(find.textContaining('a far away message', findRichText: true), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  group('members', () {
    GroupMember mem(int i, [String? name]) => GroupMember(id: 'u$i', name: name ?? 'Person $i');

    Future<void> info(WidgetTester t, GroupDetails g) async {
      t.view.physicalSize = const Size(500, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      api
        ..chatList = [const BridgedChat(id: 'chat1', platform: 'telegram', title: 'Club', kind: 'group')]
        ..groupDetails = g;
      repo = fakeDeps(messenger: api).messengers!;
      await repo.init();
      await t.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: GroupProfilePage(repo: repo, api: api, chatId: 'chat1'),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('a small group has no search; a larger one filters what is listed and asks nobody', (t) async {
      await info(t, GroupDetails(chatId: 'chat1', name: 'Club', members: [for (var i = 0; i < 5; i++) mem(i)]));
      expect(find.byKey(const ValueKey('member-search')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await info(
        t,
        GroupDetails(chatId: 'chat1', name: 'Club', members: [for (var i = 0; i < 14; i++) mem(i), mem(20, 'علي رضا')]),
      );
      await t.enterText(find.byType(TextField), 'علی');
      await t.pump();
      expect(find.text('علي رضا'), findsOneWidget, reason: 'either form of the letter finds the other');
      expect(find.text('Person 1'), findsNothing);
      await t.enterText(find.byType(TextField), 'zz');
      await t.pump();
      expect(find.text('No member with that name.'), findsOneWidget);
      expect(api.searched, isEmpty);
    });

    testWidgets('where only some are listed the page says so, and search finds the others', (t) async {
      api.memberMatches['chat1/ann'] = MemberPage(members: [mem(1, 'Ann One'), mem(900, 'Ann Far')], next: 'n');
      api.memberMatches['chat1/ann/n'] = MemberPage(members: [mem(901, 'Ann Last')]);
      await info(t, GroupDetails(chatId: 'chat1', name: 'Club', partial: true, members: [mem(1, 'Ann One'), mem(2)]));
      expect(find.textContaining('Only 2 members are listed'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'ann');
      await t.pump();
      expect(api.searched, isEmpty);
      await t.tap(find.text('Search all members'));
      await t.pumpAndSettle();
      expect(find.text('Ann One'), findsOneWidget);
      expect(find.text('Ann Far'), findsOneWidget);
      await t.tap(find.text('Show more'));
      await t.pumpAndSettle();
      expect(find.text('Ann Last'), findsOneWidget);
      expect(find.byKey(const ValueKey('members-more')), findsNothing);
      expect(api.searched, ['chat1/ann', 'chat1/ann/n']);
    });
  });

  testWidgets('Message on a profile writes to the address the network gave, on any network', (t) async {
    api
      ..chatList = [const BridgedChat(id: 'chat1', platform: 'whatsapp', loginId: 'L1', title: 'Club', kind: 'group')]
      ..profiles['chat1|lid:5'] = BridgedProfile.fromJson(const {
        'profile': {
          'chat_id': 'chat1',
          'platform': 'whatsapp',
          'user_id': 'lid:5',
          'name': 'Ann',
          'can_message': true,
          'message_to': '98912@s',
        },
      });
    repo = fakeDeps(messenger: api).messengers!;
    await repo.init();
    final opened = <String>[];
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => openChatProfile(
                c,
                repo: repo,
                api: api,
                chatId: 'chat1',
                userId: 'lid:5',
                onMessage: (id) async => opened.add(id),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('profile-message')));
    await t.pumpAndSettle();
    expect(api.started, ['98912@s']);
    expect(find.byType(ProfilePage), findsNothing);
  });
}
