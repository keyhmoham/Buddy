import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/profile/chat_profile.dart';
import 'package:tooti/src/features/messengers/presentation/profile/group_profile.dart';
import 'package:tooti/src/features/messengers/presentation/profile/person_profile.dart';
import 'package:tooti/src/features/messengers/presentation/profile/profile_words.dart';

import 'fakes.dart';
import 'themed.dart';

/// The profile of a person, a group or a channel: what the network answers is shown, what it does not say is not.
void main() {
  late FakeMessengerApi api;
  late MessengerRepository repo;

  final tg = const MessengerPlatform(
    id: 'telegram',
    name: 'Telegram',
    state: 'up',
    support: 'supported',
    logins: [MessengerLogin(id: 'L1', name: 'me', state: 'connected')],
  );

  Future<void> setUpRepo(WidgetTester tester, List<BridgedChat> chats) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = FakeMessengerApi()
      ..platformList = [tg]
      ..chatList = chats;
    repo = fakeDeps(messenger: api).messengers!;
    await repo.init();
    await repo.refreshPlatforms();
  }

  Future<void> show(
    WidgetTester tester, {
    String chat = 'chat1',
    String user = '',
    Future<void> Function(String)? onMessage,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    openChatProfile(context, repo: repo, api: api, chatId: chat, userId: user, onMessage: onMessage),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('a person', () {
    testWidgets('shows what the network answered: bio, handle, phone, presence, extra lines, a badge', (tester) async {
      await setUpRepo(tester, [chatOf()]);
      api.profiles['chat1|'] = const BridgedProfile(
        chatId: 'chat1',
        platform: 'telegram',
        name: 'Dana Lee',
        username: 'dana',
        about: 'Designer in Tehran',
        phone: '+98 912 000 0000',
        verified: true,
        rich: true,
        presence: BridgedPresence(online: true),
        commonChats: 3,
        birthday: '09-03',
        fields: [ProfileField(key: 'pronouns', label: 'Pronouns', value: 'she/her')],
      );
      await show(tester);
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
      expect(find.text('Dana Lee'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-verified')), findsOneWidget);
      // Who they are and whether they are there now share the line under the name.
      expect(find.text('\u200E@dana · online'), findsOneWidget);
      expect(find.text('Designer in Tehran'), findsOneWidget);
      expect(find.text('\u200E@dana'), findsOneWidget, reason: 'to copy, among the rows');
      expect(find.text('+98 912 000 0000'), findsOneWidget);
      expect(find.text('09-03'), findsOneWidget);
      expect(find.text('she/her'), findsOneWidget);
      expect(find.text('Groups in common'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-thin')), findsNothing);
      expect(
        find.byKey(const ValueKey('profile-email')),
        findsNothing,
        reason: 'the network gave no email, so none is drawn',
      );
    });

    testWidgets('a network that says only a name gets a plain page that says so, with nothing made up', (tester) async {
      await setUpRepo(tester, [chatOf(title: 'Dana')]);
      await show(tester);
      expect(find.text('Dana'), findsWidgets);
      expect(find.byKey(const ValueKey('profile-thin')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-phone')), findsNothing);
      expect(find.byKey(const ValueKey('profile-about')), findsNothing);
      expect(
        find.byKey(const ValueKey('profile-status')),
        findsNothing,
        reason: 'no presence was given, so none is guessed',
      );
    });

    testWidgets('a person seen in a group can be messaged: the direct chat is made and opened', (tester) async {
      await setUpRepo(tester, [chatOf(id: 'g1', title: 'Team'), chatOf(id: 'chat1')]);
      api.profiles['g1|u7'] = const BridgedProfile(
        chatId: 'g1',
        platform: 'telegram',
        userId: 'u7',
        name: 'Ann',
        canMessage: true,
        rich: true,
      );
      final opened = <String>[];
      await show(tester, chat: 'g1', user: 'u7', onMessage: (id) async => opened.add(id));
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-message')));
      await tester.pumpAndSettle();
      expect(opened, ['chat1']);
      expect(api.profileCalls, contains('g1|u7'));
    });

    testWidgets('no Message action where the network does not say it can open a chat', (tester) async {
      await setUpRepo(tester, [chatOf(id: 'g1', title: 'Team')]);
      api.profiles['g1|u7'] = const BridgedProfile(
        chatId: 'g1',
        platform: 'telegram',
        userId: 'u7',
        name: 'Ann',
        rich: true,
      );
      await show(tester, chat: 'g1', user: 'u7');
      expect(find.byKey(const ValueKey('profile-message')), findsNothing);
    });

    testWidgets('the person\'s own chat can be muted from its profile', (tester) async {
      await setUpRepo(tester, [chatOf()]);
      await show(tester);
      expect(find.text('Mute'), findsOneWidget);
    });

    testWidgets('the menu of the profile pins the chat and copies the username', (tester) async {
      await setUpRepo(tester, [chatOf()]);
      api.profiles['chat1|'] = const BridgedProfile(
        chatId: 'chat1',
        platform: 'telegram',
        name: 'Dana',
        username: 'dana',
      );
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await show(tester);
      await tester.tap(find.byKey(const ValueKey('profile-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy username'));
      await tester.pumpAndSettle();
      expect(copied, '@dana');
      await tester.tap(find.byKey(const ValueKey('profile-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pin chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('profile-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Unpin chat'), findsOneWidget);
    });

    testWidgets('a failed read says why and can be tried again', (tester) async {
      await setUpRepo(tester, [chatOf()]);
      api.profiles.clear();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: PersonProfilePage(repo: repo, api: api, chatId: 'missing'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('no such chat'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('a group or channel', () {
    BridgedChat grp(String id, String title, {String kind = 'group'}) =>
        BridgedChat(id: id, platform: 'telegram', title: title, kind: kind, caps: const BridgedCaps(), activityAt: 1);

    GroupDetails details() => const GroupDetails(
      chatId: 'g1',
      name: 'Team',
      topic: 'weekly plans',
      can: GroupCan(leave: true),
      members: [
        GroupMember(id: 'u1', name: 'Me', me: true),
        GroupMember(id: 'u7', name: 'Ann'),
      ],
    );

    testWidgets('a channel shows subscribers, who is online, its link and what the network told', (tester) async {
      await setUpRepo(tester, [grp('g1', 'News', kind: 'channel')]);
      api.groupDetails = const GroupDetails(
        chatId: 'g1',
        name: 'News',
        topic: 'daily',
        can: GroupCan(),
        members: [GroupMember(id: 'u7', name: 'Ann')],
      );
      api.profiles['g1|'] = BridgedProfile(
        chatId: 'g1',
        platform: 'telegram',
        kind: 'channel',
        name: 'News',
        about: 'daily',
        username: 'news',
        members: 1200,
        online: 14,
        verified: true,
        rich: true,
        inviteLink: 'https://t.me/news',
        slowmodeSeconds: 30,
        created: DateTime(2020, 5, 17),
      );
      await show(tester, chat: 'g1');
      expect(find.text('1200 subscribers, 14 online · Telegram'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-verified')), findsOneWidget);
      expect(find.text('https://t.me/news'), findsOneWidget);
      expect(find.text('30 seconds'), findsOneWidget);
      expect(find.text('May 17, 2020'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-thin')), findsNothing);
    });

    testWidgets('a group on a network that says little keeps its name, topic and members and says so', (tester) async {
      await setUpRepo(tester, [grp('g1', 'Team')]);
      api.groupDetails = details();
      await show(tester, chat: 'g1');
      expect(find.text('2 members · Telegram'), findsOneWidget);
      expect(find.byKey(const ValueKey('group-topic-text')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-thin')), findsOneWidget);
    });

    testWidgets('tapping a member opens that person\'s profile, with their id', (tester) async {
      await setUpRepo(tester, [grp('g1', 'Team')]);
      api.groupDetails = details();
      api.profiles['g1|u7'] = const BridgedProfile(
        chatId: 'g1',
        platform: 'telegram',
        userId: 'u7',
        name: 'Ann',
        about: 'hello',
        rich: true,
      );
      await show(tester, chat: 'g1');
      await tester.tap(find.text('Ann'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);
      expect(api.profileCalls, contains('g1|u7'));
      expect(
        find.byType(GroupProfilePage, skipOffstage: false),
        findsOneWidget,
        reason: 'the group page is still under it',
      );
    });
  });

  group('opening a profile from a chat', () {
    Future<void> openRoom(WidgetTester tester, List<BridgedChat> chats, String id) async {
      await setUpRepo(tester, chats);
      api.messages[id] = [msg(r'$1', 'hello there', ts: 1, name: 'Ann')];
      final deps = fakeDeps(messenger: api);
      repo = deps.messengers!;
      await repo.init();
      await tester.pumpWidget(
        deps.wrap(
          MaterialApp(
            home: BridgedRoomPage(repo: repo, api: api, chatId: id, platformName: 'Telegram'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the title of a direct chat opens the person\'s profile', (tester) async {
      await openRoom(tester, [chatOf()], 'chat1');
      await tester.tap(find.text('Dana').first);
      await tester.pumpAndSettle();
      expect(api.profileCalls, contains('chat1|'));
    });

    testWidgets('the avatar beside a message in a group opens that sender\'s profile', (tester) async {
      final group = const BridgedChat(
        id: 'g1',
        platform: 'telegram',
        title: 'Team',
        kind: 'group',
        members: 3,
        caps: BridgedCaps(),
        activityAt: 1,
      );
      await openRoom(tester, [group], 'g1');
      api.groupDetails = const GroupDetails(chatId: 'g1', name: 'Team', members: []);
      final avatar = find.byKey(const ValueKey(r'avatar-$1'));
      expect(avatar, findsOneWidget);
      await tester.tap(avatar);
      await tester.pumpAndSettle();
      expect(api.profileCalls, contains('g1|@dana'));
      expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
    });
  });

  group('words', () {
    testWidgets('presence in words: online, an exact time, a coarse bucket, or nothing', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      final now = DateTime(2026, 12, 23, 15, 0);
      expect(presenceText(ctx, const BridgedPresence(online: true), now: now), 'online');
      expect(
        presenceText(ctx, BridgedPresence(lastSeen: DateTime(2026, 12, 23, 9, 5)), now: now),
        'last seen today at 09:05',
      );
      expect(
        presenceText(ctx, BridgedPresence(lastSeen: DateTime(2026, 12, 22, 23, 59)), now: now),
        'last seen yesterday at 23:59',
      );
      expect(presenceText(ctx, const BridgedPresence(approx: 'last_week'), now: now), 'last seen within a week');
      expect(presenceText(ctx, const BridgedPresence(), now: now), '');
      expect(presenceText(ctx, null, now: now), '');
      expect(spanText(ctx, 30), '30 seconds');
      expect(spanText(ctx, 3600), '1 hour');
      expect(spanText(ctx, 7 * 86400), '7 days');
    });
  });
}
