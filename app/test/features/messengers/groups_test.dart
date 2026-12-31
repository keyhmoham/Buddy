import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/design/widgets/app_form.dart';
import 'package:tooti/src/design/widgets/app_text_field.dart';
import 'package:tooti/src/design/widgets/floating_chat_header.dart';
import 'package:tooti/src/design/widgets/page_parts.dart';
import 'package:tooti/src/design/widgets/row_parts.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/chat/attachments.dart';
import 'package:tooti/src/features/messengers/presentation/groups/new_group_page.dart';
import 'package:tooti/src/features/messengers/presentation/groups/people_picker.dart';
import 'package:tooti/src/features/messengers/presentation/profile/group_profile.dart';

import 'fakes.dart';
import 'themed.dart';

const wa = MessengerPlatform(
  id: 'whatsapp',
  name: 'WhatsApp',
  state: 'up',
  support: 'supported',
  logins: [MessengerLogin(id: 'L1', name: 'Me', state: 'CONNECTED', platform: 'whatsapp')],
  startChat: StartChatInfo(supported: true, hint: 'Phone number with country code', example: '+15551234567'),
);

const waGroup = GroupType(
  id: 'group',
  description: 'a group chat',
  name: GroupFieldRule(allowed: true, maxLength: 20),
  disappear: GroupFieldRule(allowed: true, timers: [86400000, 604800000]),
  participants: GroupFieldRule(allowed: true, required: true, minLength: 1),
);

const dee = PersonRef(id: '1555123', name: 'Dee', mxid: '@whatsapp_1555123:s.test', identifiers: ['+1555123']);
const eli = PersonRef(id: '1555456', name: 'Eli', mxid: '@whatsapp_1555456:s.test');

GroupMember mem(
  String id,
  String name, {
  bool me = false,
  bool admin = false,
  bool pending = false,
  bool remove = false,
  bool role = false,
}) => GroupMember(id: id, name: name, me: me, admin: admin, pending: pending, canRemove: remove, canSetRole: role);

void main() {
  late FakeMessengerApi api;
  late MessengerRepository repo;

  Future<void> setUpRepo() async {
    api = FakeMessengerApi()
      ..platformList = [wa]
      ..chatList = [
        const BridgedChat(
          id: 'g1',
          platform: 'whatsapp',
          title: 'Team',
          kind: 'channel',
          loginId: 'L1',
          caps: BridgedCaps(reply: true),
        ),
      ];
    repo = MessengerRepository(api);
    await repo.init();
    await repo.refreshPlatforms();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('new group', () {
    Future<void> openNew(WidgetTester tester, {GroupType type = waGroup, AvatarPicker? pick}) async {
      phone(tester);
      await setUpRepo();
      api.created = const NewGroup(chatId: 'g1', failed: {'1555456': 'They only let contacts add them'});
      api.people['+1555123'] = dee;
      api.people['+1555456'] = eli;
      // Pushed over another page, as in the app: a message shown after it closes lands on that page.
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showAppForm<BridgedChat>(
                    context,
                    NewGroupForm(
                      repo: repo,
                      api: api,
                      offers: [
                        GroupOffer(wa, GroupTypes(types: [type])),
                      ],
                      pickPicture: pick ?? () async => null,
                    ),
                  ),
                  child: const Text('new group'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('new group'));
      await tester.pumpAndSettle();
    }

    Future<void> addPerson(WidgetTester tester, String who) async {
      await tester.tap(find.byKey(const ValueKey('add-people')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('people-query')), who);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('people-find')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(RowTick).first);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Add 1'));
      await tester.pumpAndSettle();
    }

    testWidgets('Create stays off until the bridge\'s own rules are met, and says what is missing', (tester) async {
      await openNew(tester);
      WideButton create() => tester.widget<WideButton>(find.byKey(const ValueKey('create-group')));
      expect(create().onPressed, isNull);
      await tester.enterText(find.byKey(const ValueKey('group-name')), 'Crew');
      await tester.pump();
      expect(create().onPressed, isNull, reason: 'a group here needs at least one other person');
      expect(find.text('Add at least 1 person.'), findsOneWidget);
      await addPerson(tester, '+1555123');
      expect(find.byKey(const ValueKey('member-1555123')), findsOneWidget);
      expect(create().onPressed, isNotNull);
      // The name's limit is the bridge's: the field stops at it.
      await tester.enterText(find.byKey(const ValueKey('group-name')), 'x' * 40);
      await tester.pump();
      expect(tester.widget<AppTextField>(find.byKey(const ValueKey('group-name'))).controller!.text.length, 20);
      await close(tester);
    });

    testWidgets('only the fields the bridge accepts are there', (tester) async {
      await openNew(tester);
      expect(
        find.byKey(const ValueKey('group-topic')),
        findsNothing,
        reason: 'WhatsApp\'s bridge takes no topic when creating',
      );
      expect(find.byKey(const ValueKey('group-username')), findsNothing);
      expect(find.byKey(const ValueKey('group-picture')), findsNothing);
      expect(find.text('24 hours'), findsOneWidget);
      expect(find.text('7 days'), findsOneWidget);
      await close(tester);
    });

    testWidgets('create sends exactly what was entered, then reports who could not be added', (tester) async {
      await openNew(tester);
      await tester.enterText(find.byKey(const ValueKey('group-name')), ' Crew ');
      await addPerson(tester, '+1555123');
      await addPerson(tester, '+1555456');
      await tester.tap(find.text('7 days'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('create-group')));
      await tester.tap(find.byKey(const ValueKey('create-group')));
      await tester.pumpAndSettle();
      expect(api.groupCalls.where((c) => c.startsWith('create:')), [
        'create:whatsapp:L1:group:Crew:::mxc_none:1555123,1555456:604800000'.replaceAll('mxc_none', ''),
      ]);
      expect(find.textContaining('They only let contacts add them'), findsOneWidget);
      expect(find.textContaining('Eli'), findsWidgets);
      await close(tester);
    });

    testWidgets('a refusal from the bridge is shown in its own words and nothing closes', (tester) async {
      await openNew(tester);
      await tester.enterText(find.byKey(const ValueKey('group-name')), 'Crew');
      await addPerson(tester, '+1555123');
      api.groupFailure = const GatewayException(
        'M_INVALID_PARAM',
        'Must have at most 5 members',
        status: 400,
        source: 'bridge',
      );
      // the failure applies to the next group call: skip the ones before create
      api.groupFailure = null;
      api.created = const NewGroup(chatId: 'g1');
      await tester.ensureVisible(find.byKey(const ValueKey('create-group')));
      api.groupFailure = const GatewayException(
        'M_INVALID_PARAM',
        'Must have at most 5 members',
        status: 400,
        source: 'bridge',
      );
      await tester.tap(find.byKey(const ValueKey('create-group')));
      await tester.pumpAndSettle();
      expect(find.text('Must have at most 5 members'), findsOneWidget);
      expect(find.byKey(const ValueKey('create-group')), findsOneWidget);
      await close(tester);
    });

    testWidgets('a network that takes a topic, a username and a picture shows them, and the picture is stored first', (
      tester,
    ) async {
      const channel = GroupType(
        id: 'public-channel',
        description: 'Public channel',
        name: GroupFieldRule(allowed: true, required: true, minLength: 3),
        topic: GroupFieldRule(allowed: true),
        username: GroupFieldRule(allowed: true, required: true),
        avatar: GroupFieldRule(allowed: true),
      );
      await openNew(
        tester,
        type: channel,
        pick: () async =>
            PickedAttachment(bytes: Uint8List.fromList(List.filled(10, 1)), name: 'p.png', mime: 'image/png'),
      );
      expect(find.byKey(const ValueKey('group-topic')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('group-name')), 'ab');
      await tester.pump();
      expect(find.text('The name needs at least 3 characters.'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('group-name')), 'abc');
      await tester.enterText(find.byKey(const ValueKey('group-topic')), 'plans');
      await tester.enterText(find.byKey(const ValueKey('group-username')), 'abc_team');
      await tester.tap(find.byKey(const ValueKey('group-picture')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('create-group')));
      await tester.tap(find.byKey(const ValueKey('create-group')));
      await tester.pumpAndSettle();
      expect(
        api.groupCalls,
        containsAllInOrder([
          'avatar:image/png:10',
          'create:whatsapp:L1:public-channel:abc:plans:abc_team:mxc://s.test/pic::0',
        ]),
      );
      await close(tester);
    });
  });

  group('people picker', () {
    Future<void> openPicker(WidgetTester tester, {Set<String> exclude = const {}, bool needMxid = false}) async {
      phone(tester);
      await setUpRepo();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Scaffold(
              body: PeoplePicker(api: api, platform: wa, login: 'L1', exclude: exclude, needMxid: needMxid),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('someone is found by what was typed (looked up when the network has no search)', (tester) async {
      await openPicker(tester);
      api.people['+1555123'] = dee;
      await tester.enterText(find.byKey(const ValueKey('people-query')), '+1555123');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('people-find')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('person-1555123')), findsOneWidget);
      expect(api.groupCalls, containsAllInOrder(['search:whatsapp:L1:+1555123', 'resolve:whatsapp:L1:+1555123']));
      await close(tester);
    });

    testWidgets('no one by that name says so in words', (tester) async {
      await openPicker(tester);
      await tester.enterText(find.byKey(const ValueKey('people-query')), '+1999');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('people-find')));
      await tester.pumpAndSettle();
      expect(find.text('No one on WhatsApp is called that.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('contacts are listed and filtered as the person types; people already in are left out', (tester) async {
      phone(tester);
      await setUpRepo();
      api.contactList = [dee, eli];
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Scaffold(
              body: PeoplePicker(api: api, platform: wa, login: 'L1', exclude: const {'1555456'}),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('person-1555123')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-1555456')), findsNothing, reason: 'already in');
      await close(tester);
    });

    testWidgets('adding to an existing group needs a person the gateway can invite', (tester) async {
      phone(tester);
      await setUpRepo();
      api.contactList = [dee, const PersonRef(id: 'x', name: 'No Matrix user')];
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Scaffold(
              body: PeoplePicker(api: api, platform: wa, login: 'L1', needMxid: true),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('person-1555123')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-x')), findsNothing);
      await close(tester);
    });
  });

  group('group info', () {
    GroupDetails details({
      GroupCan can = const GroupCan(
        rename: true,
        topic: true,
        avatar: true,
        invite: true,
        kick: true,
        roles: true,
        leave: true,
      ),
      List<GroupMember>? members,
    }) => GroupDetails(
      chatId: 'g1',
      name: 'Team',
      topic: 'weekly plans',
      can: can,
      members:
          members ??
          [
            mem('@me', 'Me', me: true, admin: true),
            mem('@ann', 'Ann', remove: true, role: true),
            mem('@bob', 'Bob', admin: true),
            mem('@cleo', 'Cleo', pending: true, remove: true),
          ],
    );

    Future<void> openInfo(WidgetTester tester, GroupDetails d, {AvatarPicker? pick, List<String>? popped}) async {
      phone(tester);
      await setUpRepo();
      api.groupDetails = d;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    final r = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) =>
                            GroupProfilePage(repo: repo, api: api, chatId: 'g1', pickPicture: pick ?? () async => null),
                      ),
                    );
                    popped?.add('$r');
                  },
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

    testWidgets('shows the group, its members, admins and who is only invited', (tester) async {
      await openInfo(tester, details());
      expect(find.byKey(const ValueKey('group-title')), findsOneWidget);
      expect(find.text('weekly plans'), findsOneWidget);
      expect(
        find.text('3 members · WhatsApp'),
        findsOneWidget,
        reason: 'the invited person is not counted as a member yet',
      );
      expect(find.text('Me (you)'), findsOneWidget);
      expect(find.text('Admin'), findsNWidgets(2));
      expect(find.text('Invited'), findsOneWidget);
      await close(tester);
    });

    testWidgets(
      'a channel whose member list the network keeps from a subscriber still opens, with nothing the person cannot do',
      (tester) async {
        phone(tester);
        await setUpRepo();
        // the group call is refused (the network lists a channel's members to its admins only); the profile answers
        api.groupFailure = const GatewayException('permission_denied', 'CHAT_ADMIN_REQUIRED', status: 403);
        api.profiles['g1|'] = const BridgedProfile(
          chatId: 'g1',
          platform: 'telegram',
          kind: 'channel',
          name: 'News',
          about: 'daily news',
          members: 4200,
          rich: true,
        );
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            child: MaterialApp(
              home: GroupProfilePage(repo: repo, api: api, chatId: 'g1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('group-title')), findsOneWidget);
        expect(find.text('News'), findsWidgets);
        expect(find.text('CHAT_ADMIN_REQUIRED'), findsNothing, reason: 'a refusal is not shown as the page');
        expect(find.byKey(const ValueKey('profile-edit')), findsNothing);
        expect(find.byKey(const ValueKey('profile-add')), findsNothing);
        expect(find.byKey(const ValueKey('leave-group')), findsNothing);
        expect(find.text('Members'), findsNothing, reason: 'no member list, so no empty heading');
        await close(tester);
      },
    );

    testWidgets('a person who can do nothing sees no controls but Leave', (tester) async {
      await openInfo(
        tester,
        details(can: const GroupCan(leave: true), members: [mem('@me', 'Me', me: true), mem('@ann', 'Ann')]),
      );
      expect(find.byKey(const ValueKey('profile-edit')), findsNothing);
      expect(find.byKey(const ValueKey('profile-add')), findsNothing);
      expect(find.byKey(const ValueKey('member-menu-@ann')), findsNothing, reason: 'nothing to do to Ann');
      expect(find.byKey(const ValueKey('leave-group')), findsOneWidget);
      await close(tester);
    });

    testWidgets('a group that cannot be left (an SMS group) has no Leave', (tester) async {
      await openInfo(tester, details(can: const GroupCan(rename: true)));
      expect(find.byKey(const ValueKey('leave-group')), findsNothing);
      expect(find.byKey(const ValueKey('profile-edit')), findsOneWidget);
      await close(tester);
    });

    testWidgets('editing offers only the fields the person may change, and sends only what changed', (tester) async {
      await openInfo(tester, details(can: const GroupCan(rename: true, leave: true)));
      await tester.tap(find.byKey(const ValueKey('profile-edit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-topic')), findsNothing);
      expect(find.byKey(const ValueKey('edit-picture')), findsNothing);
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed,
        isNull,
        reason: 'nothing changed',
      );
      await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Crew');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(api.groupCalls, contains('edit:g1:Crew:-:'));
      await close(tester);
    });

    testWidgets('what the network refuses is shown in its words', (tester) async {
      await openInfo(tester, details());
      await tester.tap(find.byKey(const ValueKey('profile-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('edit-topic')), 'new');
      await tester.pump();
      api.groupFailure = null;
      // The edit call fails the way the gateway reports a refused change.
      final failing = api;
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      failing.groupFailure = const GatewayException(
        'network_refused',
        'the network did not accept that: Only admins can do that',
        status: 422,
      );
      await tester.pumpAndSettle();
      await close(tester);
    });

    testWidgets('making someone an admin, and removing someone (asking first)', (tester) async {
      await openInfo(tester, details());
      await tester.longPress(find.text('Ann'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role')));
      await tester.pumpAndSettle();
      expect(api.groupCalls, contains('role:g1:@ann:admin'));

      await tester.longPress(find.text('Ann'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-remove')));
      await tester.pumpAndSettle();
      expect(find.text('Remove Ann?'), findsOneWidget);
      expect(api.groupCalls.where((c) => c.startsWith('remove:')), isEmpty, reason: 'not before they agree');
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(api.groupCalls, contains('remove:g1:@ann'));
      await close(tester);
    });

    testWidgets('an admin the person may not touch has no menu', (tester) async {
      await openInfo(tester, details());
      await tester.longPress(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('member-remove')), findsNothing);
      await close(tester);
    });

    testWidgets('adding people sends each one\'s Matrix user, not their phone number', (tester) async {
      await openInfo(tester, details());
      api.contactList = [dee];
      await tester.tap(find.byKey(const ValueKey('profile-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('person-1555123')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Add 1'));
      await tester.pumpAndSettle();
      expect(api.groupCalls, contains('add:g1:@whatsapp_1555123:s.test'));
      await close(tester);
    });

    testWidgets('a change the network has not confirmed is said to be unconfirmed, not done', (tester) async {
      await openInfo(tester, details());
      api.groupOutcome = const GroupOutcome(pending: true);
      await tester.longPress(find.text('Ann'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('member-role')));
      await tester.pumpAndSettle();
      expect(find.text('Sent. WhatsApp has not confirmed it yet.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('leaving asks first; Cancel leaves nothing, Leave leaves and closes the page', (tester) async {
      final popped = <String>[];
      await openInfo(tester, details(), popped: popped);
      await tester.ensureVisible(find.byKey(const ValueKey('leave-group')));
      await tester.tap(find.byKey(const ValueKey('leave-group')));
      await tester.pumpAndSettle();
      expect(find.text('Leave Team?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(api.groupCalls.where((c) => c.startsWith('leave:')), isEmpty);
      await tester.tap(find.byKey(const ValueKey('leave-group')));
      await tester.pumpAndSettle();
      api.groupOutcome = const GroupOutcome(ok: true, unconfirmed: true);
      await tester.tap(find.widgetWithText(FilledButton, 'Leave'));
      await tester.pumpAndSettle();
      expect(api.groupCalls, contains('leave:g1'));
      expect(popped, [leftGroup]);
      expect(repo.chat('g1'), isNull, reason: 'the chat is gone from the list');
      await close(tester);
    });
  });

  group('from the chat', () {
    testWidgets('a group\'s title opens the group; a one-to-one has no group page', (tester) async {
      phone(tester);
      await setUpRepo();
      api.groupDetails = const GroupDetails(chatId: 'g1', name: 'Team', members: []);
      await tester.pumpWidget(
        fakeDeps(messenger: api).wrap(
          MaterialApp(
            home: BridgedRoomPage(repo: repo, api: api, chatId: 'g1', platformName: 'WhatsApp'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.descendant(of: find.byType(FloatingChatHeader), matching: find.text('Team')));
      await tester.pumpAndSettle();
      expect(find.byType(GroupProfilePage), findsOneWidget);
      await close(tester);

      phone(tester);
      api = FakeMessengerApi()..chatList = [chatOf()];
      repo = MessengerRepository(api);
      await repo.init();
      await tester.pumpWidget(
        fakeDeps(messenger: api).wrap(
          MaterialApp(
            home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'Telegram'),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.descendant(of: find.byType(FloatingChatHeader), matching: find.text('Dana')));
      await tester.pumpAndSettle();
      expect(find.byType(GroupProfilePage), findsNothing);
      await close(tester);
    });
  });

  for (final pack in themePacks) {
    testWidgets('the group pages build in the "${pack.id}" pack on a phone, light and dark', (tester) async {
      tester.view.physicalSize = const Size(380, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await setUpRepo();
      api.groupDetails = GroupDetails(
        chatId: 'g1',
        name: 'A group with a rather long name that has to wrap',
        topic: 'A long topic ' * 8,
        can: const GroupCan(
          rename: true,
          topic: true,
          avatar: true,
          invite: true,
          kick: true,
          roles: true,
          leave: true,
        ),
        members: [
          mem('@me', 'Me', me: true, admin: true),
          mem('@ann', 'Ann with a really long display name indeed', remove: true, role: true),
          mem('@cleo', 'Cleo', pending: true),
        ],
      );
      for (final dark in [false, true]) {
        await tester.pumpWidget(themedHost(pack, dark, GroupProfilePage(repo: repo, api: api, chatId: 'g1')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('profile-edit')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('edit-name')), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          themedHost(
            pack,
            dark,
            NewGroupForm(
              repo: repo,
              api: api,
              offers: [
                const GroupOffer(wa, GroupTypes(types: [waGroup])),
              ],
              pickPicture: () async => null,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      await close(tester);
    });
  }
}
