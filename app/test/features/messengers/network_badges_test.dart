import 'package:buddy/src/domain/models/chat_summary.dart';
import 'package:buddy/src/features/messengers/presentation/network_badges.dart';
import 'package:flutter_test/flutter_test.dart';

ChatSummary chat(String id, {String network = ''}) =>
    ChatSummary(spaceId: network.isEmpty ? 's$id' : 'bridge:$network', roomId: id, direct: true, network: network);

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
}
