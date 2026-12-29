import 'dart:convert';
import 'dart:typed_data';

import 'package:buddy/src/core/map/geocoder.dart';
import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_group.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:buddy/src/features/messengers/presentation/chat/location_picker.dart';
import 'package:buddy/src/features/messengers/presentation/chat/message_ops.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';

const rich = BridgedCaps(
  reply: true,
  reaction: true,
  files: true,
  caption: true,
  image: true,
  location: true,
  contact: true,
  forward: true,
  pinMessage: true,
  star: true,
  silent: true,
  schedule: true,
  viewOnce: true,
  setDisappear: true,
  disappearingMs: [86400000, 604800000],
);

void main() {
  test('a place is read from coordinates or a map link, and nothing else', () {
    expect(parsePlace('35.7, 51.4'), (lat: 35.7, lng: 51.4));
    expect(parsePlace('geo:35.7,51.4'), (lat: 35.7, lng: 51.4));
    expect(parsePlace('https://www.google.com/maps/@35.7,51.4,15z'), (lat: 35.7, lng: 51.4));
    expect(parsePlace('https://www.openstreetmap.org/?mlat=35.7&mlon=51.4'), (lat: 35.7, lng: 51.4));
    expect(parsePlace('-33.86 151.2'), (lat: -33.86, lng: 151.2));
    expect(parsePlace('95, 10'), isNull, reason: 'latitude beyond the pole');
    expect(parsePlace('hello'), isNull);
    expect(mapLink('geo:35.700000,51.400000')!.host, 'www.openstreetmap.org');
    expect(mapLink('somewhere'), isNull);
  });

  test('the node\'s message flags and the chat\'s new capabilities are read', () {
    final m = BridgedMessage.fromJson({
      'id': '1',
      'sender': <String, dynamic>{},
      'forwarded': true,
      'view_once': true,
      'pinned': true,
      'starred': true,
      'expires_at': 99,
    });
    expect((m.forwarded, m.viewOnce, m.pinned, m.starred, m.expiresAt), (true, true, true, true, 99));
    final c = BridgedCaps.fromJson({
      'forward': true,
      'pin_message': true,
      'silent': true,
      'schedule': true,
      'view_once': true,
      'set_disappear': true,
      'star': true,
      'contact': true,
      'video_note': true,
    });
    expect(
      [
        c.forward,
        c.pinMessage,
        c.silent,
        c.schedule,
        c.viewOnce,
        c.setDisappear,
        c.star,
        c.contact,
        c.videoNote,
      ].every((b) => b),
      isTrue,
    );
    expect(BridgedCaps.fromJson({}).forward, isFalse);
    expect(BridgedCaps.fromJson({'thread_start': true}).threadStart, isTrue);
    expect(BridgedCaps.fromJson({}).threadStart, isFalse);
  });

  test('a disappeared message is not shown from an earlier copy', () async {
    final api = FakeMessengerApi()..chatList = [chatOf(caps: rich)];
    final now = DateTime.now().millisecondsSinceEpoch;
    api.messages['chat1'] = [
      BridgedMessage(
        id: '1',
        chatId: 'chat1',
        sender: const BridgedSender(id: 'a', name: 'Ann'),
        kind: 'text',
        body: 'gone',
        ts: 1,
        expiresAt: now - 1000,
      ),
      BridgedMessage(
        id: '2',
        chatId: 'chat1',
        sender: const BridgedSender(id: 'a', name: 'Ann'),
        kind: 'text',
        body: 'still here',
        ts: 2,
        expiresAt: now + 600000,
      ),
    ];
    final repo = MessengerRepository(api);
    addTearDown(repo.dispose);
    await repo.openChat('chat1');
    expect([for (final m in repo.messagesOf('chat1')) m.body], ['still here']);
  });

  group('in the chat screen', () {
    late FakeMessengerApi api;

    Future<MessengerRepository> open(WidgetTester tester, {BridgedCaps caps = rich}) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      api = FakeMessengerApi()
        ..chatList = [
          chatOf(caps: caps),
          BridgedChat(
            id: 'chat2',
            platform: 'telegram',
            title: 'Project team',
            kind: 'group',
            caps: caps,
            activityAt: 5,
          ),
        ]
        ..messages['chat1'] = [
          msg(r'$1', 'Send me the invoice today', ts: 1),
          const BridgedMessage(
            id: r'$2',
            chatId: 'chat1',
            sender: BridgedSender(id: '@dana', name: 'Dana'),
            kind: 'text',
            body: 'See the report',
            ts: 2,
            forwarded: true,
            pinned: true,
          ),
          const BridgedMessage(
            id: r'$3',
            chatId: 'chat1',
            sender: BridgedSender(id: '@dana', name: 'Dana'),
            kind: 'location',
            body: '',
            ts: 3,
            location: 'geo:35.700000,51.400000',
          ),
        ];
      final deps = fakeDeps(messenger: api);
      final repo = deps.messengers!;
      await repo.init();
      await tester.pumpWidget(
        deps.wrap(
          MaterialApp(
            home: BridgedRoomPage(repo: repo, api: api, chatId: 'chat1', platformName: 'Telegram'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      return repo;
    }

    testWidgets('flags show on a message, and a location is a map with a pin', (tester) async {
      debugTiles = _NoTiles();
      addTearDown(() => debugTiles = null);
      final repo = await open(tester);
      expect(find.text('Forwarded'), findsOneWidget);
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.byKey(const ValueKey('location-tile')), findsOneWidget);
      expect(find.byKey(const ValueKey('place-map')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('the message menu forwards through the one forward sheet, pins and stars', (tester) async {
      final repo = await open(tester);
      await tester.longPress(find.textContaining('Send me the invoice today'));
      await tester.pumpAndSettle();
      expect(find.text('Forward'), findsOneWidget);
      expect(find.text('Pin message'), findsOneWidget);
      expect(find.text('Star message'), findsOneWidget);
      await tester.tap(find.text('Pin message'));
      await tester.pumpAndSettle();
      expect(api.ops, [r'pin $1']);
      await tester.longPress(find.textContaining('Send me the invoice today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Star message'));
      await tester.pumpAndSettle();
      await tester.longPress(find.textContaining('Send me the invoice today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forward'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('forward-to-chat1')), findsNothing, reason: 'not to the chat it is in');
      await tester.tap(find.byKey(const ValueKey('forward-to-chat2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('forward-hide-name')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('forward-hide-name')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Forward · 1'));
      await tester.pumpAndSettle();
      // The node does it: natively inside one account, as a copy anywhere else.
      expect(api.manyForwards.single.chat, 'chat1');
      expect(api.manyForwards.single.ids, [r'$1']);
      expect(api.manyForwards.single.targets, ['chat2']);
      expect(api.manyForwards.single.hide, isTrue);
      expect(find.text('Forwarded'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('a thread is started from the message menu, named after the message, only where the chat can', (
      tester,
    ) async {
      final repo = await open(tester, caps: const BridgedCaps(reply: true, threadStart: true));
      await tester.longPress(find.textContaining('Send me the invoice today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start a thread'));
      await tester.pumpAndSettle();
      expect(find.text('Name the thread'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Send me the invoice today'),
        findsOneWidget,
        reason: 'the message is the suggested name',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(api.ops, [r'thread $1 Send me the invoice today']);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('a network without these features offers none of them', (tester) async {
      final repo = await open(tester, caps: const BridgedCaps(reply: true, reaction: true));
      await tester.longPress(find.textContaining('Send me the invoice today'));
      await tester.pumpAndSettle();
      expect(find.text('Pin message'), findsNothing);
      expect(find.text('Star message'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('a long press of Send offers a silent send, which reaches the network once', (tester) async {
      final repo = await open(tester);
      await tester.enterText(find.byType(TextField).last, 'quiet one');
      await tester.pump();
      await tester.longPress(find.byKey(const ValueKey('send-options')));
      await tester.pumpAndSettle();
      expect(find.text('Send without sound'), findsOneWidget);
      expect(find.text('Schedule message'), findsOneWidget);
      await tester.tap(find.text('Send without sound'));
      await tester.pumpAndSettle();
      expect(api.sent.map((s) => s.text), ['quiet one']);
      expect(api.sendOptions, ['silent']);
      await tester.enterText(find.byType(TextField).last, 'normal');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      await tester.pump();
      expect(api.sendOptions, ['silent'], reason: 'the option was for one message only');
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets('a location and a contact are sent from the attach menu', (tester) async {
      debugTiles = _NoTiles();
      debugLocate = () async => (lat: 35.7, lng: 51.4, accuracy: 12.0);
      debugGeocoder = _Geo();
      addTearDown(() {
        debugTiles = null;
        debugLocate = null;
        debugGeocoder = null;
      });
      final repo = await open(tester);
      api.contactList = const [
        PersonRef(id: '1', name: 'Ann Lee', identifiers: ['+98 912 345 6789']),
        PersonRef(id: '2', name: 'No Number', identifiers: ['@nonumber']),
      ];
      await tester.tap(find.byTooltip('Attach file'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Location'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('place-send-here')));
      await tester.pumpAndSettle();
      expect(api.ops, ['location 35.7,51.4  ']);
      await tester.tap(find.byTooltip('Attach file'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contact'));
      await tester.pumpAndSettle();
      expect(find.text('Ann Lee'), findsOneWidget);
      expect(find.text('No Number'), findsNothing, reason: 'a person with no phone number cannot be a contact card');
      await tester.tap(find.byKey(const ValueKey('contact-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Send'));
      await tester.pumpAndSettle();
      expect(api.ops.last, 'contact 0.0,0.0 Ann Lee +98 912 345 6789');
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });

    testWidgets("the chat menu sets the disappearing timer from the network's choices", (tester) async {
      final repo = await open(tester);
      await tester.tap(find.byTooltip('Chat options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disappearing messages'));
      await tester.pumpAndSettle();
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('After 24 hours'), findsOneWidget);
      expect(find.text('After 7 days'), findsOneWidget);
      await tester.tap(find.text('After 7 days'));
      await tester.pumpAndSettle();
      expect(api.ops, ['ttl 604800']);
      await tester.pumpWidget(const SizedBox());
      repo.dispose();
    });
  });
}

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(Uint8List.fromList(_blank));
}

final _blank = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Geo implements Geocoder {
  @override
  Future<MapPlace?> reverse(double lat, double lng, {String language = 'en'}) async =>
      const MapPlace(lat: 35.7, lng: 51.4, name: 'Azadi Tower', address: 'Tehran');
  @override
  Future<List<MapPlace>> search(String query, {String language = 'en'}) async => const [
    MapPlace(lat: 48.85, lng: 2.35, name: 'Paris', address: 'France'),
  ];
}
