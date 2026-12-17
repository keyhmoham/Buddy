import 'package:buddy/src/data/models/space.dart';
import 'package:buddy/src/features/bridges/network_badges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ChatSummary chat(String id, {String network = ''}) =>
    ChatSummary(spaceId: network.isEmpty ? 's$id' : 'bridge:$network', roomId: id, direct: true, network: network);

Future<void> pump(WidgetTester t, List<NetworkBadge> badges, String? selected, ValueChanged<String?> on) =>
    t.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 360, child: NetworkBadgeBar(badges: badges, selected: selected, onSelect: on))),
    ));

void main() {
  group('networkBadgesOf', () {
    test('Decillion comes first, then messengers by chat count', () {
      final b = networkBadgesOf([
        chat('1'),
        chat('2', network: 'telegram'),
        chat('3', network: 'whatsapp'),
        chat('4', network: 'whatsapp'),
      ]);
      expect(b.map((e) => e.id), ['decillion', 'whatsapp', 'telegram']);
      expect(b.map((e) => e.chats), [1, 2, 1]);
      expect(b[1].name, 'WhatsApp');
    });

    test('a messenger with no chats has no badge, and Decillion hides with no chats', () {
      expect(networkBadgesOf([chat('1', network: 'signal')]).map((e) => e.id), ['signal']);
      expect(networkBadgesOf(const []), isEmpty);
    });

    test('the on-device Messenger plugin and the node\'s Facebook bridge share one badge', () {
      final chats = [chat('1', network: 'messenger'), chat('2', network: 'facebook')];
      final b = networkBadgesOf(chats, connected: {'messenger'});
      expect(b.map((e) => e.id), ['facebook']);
      expect(b.single.chats, 2);
    });

    test('a network that is not connected is hidden', () {
      final chats = [chat('1'), chat('2', network: 'telegram'), chat('3', network: 'signal')];
      expect(networkBadgesOf(chats, connected: {'signal'}).map((e) => e.id), ['decillion', 'signal']);
      expect(networkBadgesOf(chats, connected: <String>{}).map((e) => e.id), ['decillion']);
    });
  });

  group('NetworkBadgeBar', () {
    final four = [
      for (final n in ['decillion', 'whatsapp', 'telegram', 'signal']) NetworkBadge(id: n, name: n, chats: 1),
    ];

    testWidgets('shows logo and name for each badge, first badge top left', (t) async {
      await pump(t, four, null, (_) {});
      for (final n in ['decillion', 'whatsapp', 'telegram', 'signal']) {
        expect(find.byKey(ValueKey('network-badge-$n')), findsOneWidget);
        expect(find.text(n), findsOneWidget);
      }
      expect(find.text('WA'), findsOneWidget); // reused PlatformBadge logo
      final first = t.getTopLeft(find.byKey(const ValueKey('network-badge-decillion')));
      for (final n in ['whatsapp', 'telegram', 'signal']) {
        final p = t.getTopLeft(find.byKey(ValueKey('network-badge-$n')));
        expect(p.dy > first.dy || p.dx > first.dx, isTrue);
      }
    });

    testWidgets('lays four badges out in two rows and three in one', (t) async {
      await pump(t, four, null, (_) {});
      final ys = {for (final n in ['decillion', 'whatsapp', 'telegram', 'signal']) t.getTopLeft(find.byKey(ValueKey('network-badge-$n'))).dy};
      expect(ys.length, 2);
      await pump(t, four.take(3).toList(), null, (_) {});
      final ys1 = {for (final n in ['decillion', 'whatsapp', 'telegram']) t.getTopLeft(find.byKey(ValueKey('network-badge-$n'))).dy};
      expect(ys1.length, 1);
    });

    testWidgets('tapping picks a badge and tapping it again clears', (t) async {
      final picks = <String?>[];
      await pump(t, four, null, picks.add);
      await t.tap(find.byKey(const ValueKey('network-badge-telegram')));
      await pump(t, four, 'telegram', picks.add);
      await t.tap(find.byKey(const ValueKey('network-badge-telegram')));
      expect(picks, ['telegram', null]);
    });

    testWidgets('no badges draws nothing', (t) async {
      await pump(t, const [], null, (_) {});
      expect(find.byKey(const ValueKey('network-badges')), findsNothing);
    });
  });
}

