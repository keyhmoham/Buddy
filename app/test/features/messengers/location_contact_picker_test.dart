import 'dart:convert';
import 'dart:typed_data';

import 'package:buddy/src/core/map/geocoder.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_group.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/features/messengers/presentation/chat/contact_picker.dart';
import 'package:buddy/src/features/messengers/presentation/chat/device_location.dart';
import 'package:buddy/src/features/messengers/presentation/chat/location_picker.dart';
import 'package:buddy/src/features/messengers/presentation/chat/room_adapter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'message_ops_test.dart' show rich;
import 'themed.dart';

void main() {
  bubbleTests();
  group('the contact picker', () {
    const ann = PersonRef(id: '1', name: 'Ann Lee', identifiers: ['@ann', '+98 912 345 6789']);
    const bob = PersonRef(id: '2', name: 'Bob', identifiers: ['+1 555 123 4567']);
    const ali = PersonRef(id: '3', name: 'Ali', identifiers: ['+98 935 000 1111']);
    const slackOnly = PersonRef(id: '4', name: 'Slack Person', identifiers: ['sp@example.com']);

    test('a number is the identifier that looks like one', () {
      expect(phoneOf(ann), '+98 912 345 6789');
      expect(phoneOf(slackOnly), isNull);
      expect(phoneOf(const PersonRef(id: 'x', identifiers: ['12'])), isNull);
    });

    testWidgets('lists contacts with a number A to Z, searches, and confirms before sending', (tester) async {
      final api = FakeMessengerApi()..contactList = [ann, bob, ali, slackOnly];
      ContactShare? result;
      await tester.pumpWidget(
        themedHost(
          themePacks.first,
          false,
          Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () async => result = await pickContact(
                    context,
                    api: api,
                    platformId: 'telegram',
                    platformName: 'Telegram',
                    login: 'l1',
                    how: 'vcard',
                  ),
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Slack Person'), findsNothing);
      // Ali, Ann Lee, Bob: A-Z, under their letters.
      final ys = [
        for (final t in ['Ali', 'Ann Lee', 'Bob']) tester.getTopLeft(find.text(t)).dy,
      ];
      expect(ys, [...ys]..sort());
      await tester.enterText(find.byKey(const ValueKey('contact-search')), '555');
      await tester.pump();
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Ann Lee'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('contact-2')));
      await tester.pumpAndSettle();
      expect(find.text('This network has no contact card, so it is sent as a .vcf file.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.byKey(const ValueKey('contact-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contact-confirm')));
      await tester.pumpAndSettle();
      expect((result!.name, result!.phone), ('Bob', '+1 555 123 4567'));
    });

    testWidgets('a number can be typed in, and an empty network says so', (tester) async {
      final api = FakeMessengerApi()..contactList = [slackOnly];
      ContactShare? result;
      await tester.pumpWidget(
        themedHost(
          themePacks.first,
          false,
          Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () async => result = await pickContact(
                    context,
                    api: api,
                    platformId: 'slack',
                    platformName: 'Slack',
                    login: 'l1',
                  ),
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('None of your contacts on Slack has a phone number to share.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('contact-by-number')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('contact-name')), 'Zed');
      await tester.enterText(find.byKey(const ValueKey('contact-phone')), '12');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byKey(const ValueKey('contact-send'))).onPressed,
        isNull,
        reason: 'a too short number',
      );
      await tester.enterText(find.byKey(const ValueKey('contact-phone')), '+44 20 7946 0958');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('contact-send')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contact-confirm')));
      await tester.pumpAndSettle();
      expect((result!.name, result!.phone), ('Zed', '+44 20 7946 0958'));
    });
  });

  group('the location picker', () {
    Future<MapPlace?> open(
      WidgetTester tester, {
      required Geo geo,
      Future<Fix> Function()? locate,
      bool asLink = false,
      void Function(MapPlace?)? done,
    }) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      MapPlace? result;
      await tester.pumpWidget(
        themedHost(
          themePacks.first,
          false,
          Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await pickLocation(
                      context,
                      asLink: asLink,
                      geocoder: geo,
                      locate: locate ?? () async => (lat: 35.7, lng: 51.4, accuracy: 8.4),
                      tiles: NoTiles(),
                    );
                    done?.call(result);
                  },
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('shows a map with credit, a pin, and sends where the person is', (tester) async {
      MapPlace? got;
      await open(tester, geo: Geo(), done: (p) => got = p);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byKey(const ValueKey('map-attribution')), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.byKey(const ValueKey('map-pin')), findsOneWidget);
      expect(find.text('Accurate to 8 m'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('place-send-here')));
      await tester.pumpAndSettle();
      expect((got!.lat, got!.lng, got!.name), (35.7, 51.4, ''));
    });

    testWidgets('names what the pin is on, and sends the selected point', (tester) async {
      final geo = Geo();
      MapPlace? got;
      await open(tester, geo: geo, done: (p) => got = p);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(geo.reversed, isNotEmpty);
      expect(find.text('Azadi Tower, Tehran'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('place-send-selected')));
      await tester.pumpAndSettle();
      expect(got!.lat, closeTo(35.7, 0.01));
      expect(got!.lng, closeTo(51.4, 0.01));
    });

    testWidgets('searches only when asked, then moves the pin to the chosen place', (tester) async {
      final geo = Geo();
      MapPlace? got;
      await open(tester, geo: geo, done: (p) => got = p);
      await tester.tap(find.byKey(const ValueKey('place-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('place-search')), 'Paris');
      await tester.pump(const Duration(seconds: 2));
      expect(geo.searched, isEmpty, reason: 'typing alone must not call the geocoder');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(geo.searched, ['Paris']);
      await tester.tap(find.byKey(const ValueKey('place-result-0')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byKey(const ValueKey('place-send-selected')));
      await tester.pumpAndSettle();
      expect((got!.lat, got!.lng, got!.name), (48.85, 2.35, 'Paris'));
    });

    testWidgets('says why the position is missing, and says when the place goes as a link', (tester) async {
      await open(tester, geo: Geo(), asLink: true, locate: () async => throw const FixException(FixProblem.denied));
      expect(find.text('Location access is blocked. Allow it for this site or app in the settings.'), findsOneWidget);
      expect(find.text('This network has no map pin, so the place is sent as a link.'), findsOneWidget);
      expect(tester.widget<InkWell>(find.byKey(const ValueKey('place-send-here'))).onTap, isNull);
    });
  });

  test('a network with no location or contact message says how it will go', () {
    final c = BridgedCaps.fromJson({'location': true, 'contact': true, 'location_as': 'link', 'contact_as': 'vcard'});
    expect((c.locationAs, c.contactAs), ('link', 'vcard'));
    expect(rich.locationAs, '');
  });
}

class Geo implements Geocoder {
  final reversed = <String>[];
  final searched = <String>[];
  @override
  Future<MapPlace?> reverse(double lat, double lng, {String language = 'en'}) async {
    reversed.add('$lat,$lng');
    return MapPlace(lat: lat, lng: lng, name: 'Azadi Tower', address: 'Tehran');
  }

  @override
  Future<List<MapPlace>> search(String query, {String language = 'en'}) async {
    searched.add(query);
    return const [MapPlace(lat: 48.85, lng: 2.35, name: 'Paris', address: 'France')];
  }
}

class NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(_png);
}

final _png = Uint8List.fromList(
  base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='),
);

void bubbleTests() {
  group('shared places and contacts in the chat', () {
    testWidgets('a place is a map with a pin and the credit; a contact is a card with name and number', (tester) async {
      debugTiles = NoTiles();
      addTearDown(() => debugTiles = null);
      final place = const BridgedMessage(
        id: '1',
        chatId: 'c',
        sender: BridgedSender(id: 'a', name: 'Ann'),
        kind: 'location',
        body: '',
        ts: 1,
        location: 'geo:35.700000,51.400000',
      );
      final card = const BridgedMessage(
        id: '2',
        chatId: 'c',
        sender: BridgedSender(id: 'a', name: 'Ann'),
        kind: 'contact',
        body: 'Dee +1555',
        ts: 2,
        contact: BridgedContact(name: 'Dee Lee', phone: '+1 555 123'),
      );
      await tester.pumpWidget(
        themedHost(
          themePacks.first,
          false,
          Builder(
            builder: (context) {
              return Scaffold(
                body: Column(
                  children: [
                    bridgedBody(context, place, Colors.black, api: FakeMessengerApi(), onOpenLink: (_) {}),
                    bridgedBody(context, card, Colors.black, api: FakeMessengerApi()),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('place-map')), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.byKey(const ValueKey('contact-card')), findsOneWidget);
      expect(find.text('Dee Lee'), findsOneWidget);
      expect(find.text('+1 555 123'), findsOneWidget);
      expect(find.text('Dee +1555'), findsNothing, reason: 'the card replaces the text body');
      expect(find.text('Copy number'), findsOneWidget);
    });
  });
}
