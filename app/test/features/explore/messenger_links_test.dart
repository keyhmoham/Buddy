import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/domain/models/messenger.dart';
import 'package:tooti/src/domain/models/messenger_group.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/messengers/presentation/bridged_room_page.dart';
import 'package:tooti/src/features/messengers/presentation/found/messenger_links.dart';

import '../messengers/fakes.dart';
import '../messengers/themed.dart';
import 'fake_finder.dart';

String? read(String url) {
  final l = messengerLinkOf(Uri.parse(url));
  return l == null ? null : '${l.platform} ${l.how.name} ${l.target}${l.message.isEmpty ? '' : ' #${l.message}'}';
}

void main() {
  test('links to chats, people and pages say what they lead to', () {
    expect(read('https://t.me/flutterdev'), 'telegram look @flutterdev');
    expect(read('https://t.me/s/flutterdev'), 'telegram look @flutterdev');
    expect(read('https://t.me/flutterdev/42'), 'telegram look @flutterdev #42');
    expect(read('https://t.me/flutterdev/7/42'), 'telegram look @flutterdev #42');
    expect(read('https://t.me/+AbCdEf12345'), 'telegram look +AbCdEf12345');
    expect(read('https://t.me/joinchat/AbCdEf12345'), 'telegram look +AbCdEf12345');
    expect(read('https://t.me/+989121234567'), 'telegram start +989121234567');
    expect(read('https://wa.me/989121234567?text=hi'), 'whatsapp start +989121234567');
    expect(read('https://api.whatsapp.com/send?phone=98%20912-1234567'), 'whatsapp start +989121234567');
    expect(read('https://chat.whatsapp.com/AbCdEf12345'), 'whatsapp look invite:AbCdEf12345');
    expect(read('https://chat.whatsapp.com/invite/AbCdEf12345'), 'whatsapp look invite:AbCdEf12345');
    expect(read('https://whatsapp.com/channel/0029AbCdEf'), 'whatsapp look channel:0029AbCdEf');
    expect(read('https://signal.me/#p/+989121234567'), 'signal start https://signal.me/#p/+989121234567');
    expect(read('https://bsky.app/profile/ann.test'), 'bluesky page ann.test');
  });

  test('what only the network can show is left to the browser', () {
    for (final url in [
      'https://example.com/flutterdev',
      'https://t.me/',
      'https://t.me/addstickers/Cats',
      'https://t.me/share/url?url=x',
      'https://t.me/c/123/4',
      'https://t.me/somebot?start=x',
      'https://t.me/proxy?server=1',
      'https://t.me/bot/app',
      'https://wa.me/message/ABC',
      'https://whatsapp.com/download',
      'https://signal.me/',
      'ftp://t.me/flutterdev',
      'https://bsky.app/%zz',
    ]) {
      expect(read(url), isNull, reason: url);
    }
  });

  group('a link in a chat', () {
    late FakeFinderApi api;
    late List<Uri> browser;

    Future<void> tapLink(WidgetTester t, String url) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(500, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      browser = [];
      api
        ..chatList = [chatOf(caps: const BridgedCaps(buttons: true))]
        ..platformList = [findPlatform('telegram', 'Telegram', telegramFinds)]
        ..messages['chat1'] = [
          BridgedMessage(
            id: 'm',
            chatId: 'chat1',
            sender: const BridgedSender(id: 'd', name: 'Dana'),
            kind: 'text',
            body: 'look',
            ts: 1,
            buttons: [
              [BridgedButton(id: 'b', text: 'Go', kind: 'url', url: url)],
            ],
          ),
        ];
      final deps = fakeDeps(messenger: api);
      await deps.messengers!.init();
      await deps.messengers!.refreshPlatforms();
      await t.pumpWidget(
        deps.wrap(
          MaterialApp(
            home: BridgedRoomPage(
              repo: deps.messengers!,
              api: api,
              chatId: 'chat1',
              platformName: 'Telegram',
              openUrl: (u) async => browser.add(u),
            ),
          ),
        ),
      );
      await t.pump();
      await t.pump();
      await t.tap(find.text('Go'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    testWidgets('to a channel opens it here, to be looked at', (t) async {
      api = FakeFinderApi()
        ..peeks['@flutterdev'] = const FoundPeek(
          chat: BridgedChat(id: 'ch9', platform: 'telegram', title: 'Flutter news', kind: 'channel'),
          canJoin: true,
          canRead: true,
        );
      await tapLink(t, 'https://t.me/flutterdev');
      expect(find.text('Join channel'), findsOneWidget);
      expect(browser, isEmpty);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('to a private group says its name before joining', (t) async {
      api = FakeFinderApi()
        ..peeks['+AbCdEf12345'] = const FoundPeek(
          chat: BridgedChat(id: 'g9', platform: 'telegram', title: 'Book club', kind: 'group', members: 12),
          canJoin: true,
        );
      await tapLink(t, 'https://t.me/+AbCdEf12345');
      expect(find.text('Book club'), findsOneWidget);
      await t.tap(find.text('Join'));
      await t.pump();
      expect(api.joined, ['+AbCdEf12345']);
      expect(browser, isEmpty);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('the network does not know goes to the browser, and so does any other', (t) async {
      api = FakeFinderApi();
      await tapLink(t, 'https://t.me/nobodyhere');
      expect(browser, [Uri.parse('https://t.me/nobodyhere')]);
      await t.pumpWidget(const SizedBox());
      await tapLink(t, 'https://wa.me/989121234567'); // no WhatsApp account
      expect(browser, [Uri.parse('https://wa.me/989121234567')]);
      expect(api.started, isEmpty);
      await t.pumpWidget(const SizedBox());
    });
  });
}
