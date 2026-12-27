import 'package:buddy/src/features/messengers/presentation/mini_app/mini_app_state.dart';
import 'package:buddy/src/features/messengers/presentation/mini_app/telegram_launch.dart';
import 'package:buddy/src/features/messengers/presentation/mini_app/telegram_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Host implements MiniAppHost {
  bool closed = false;
  final links = <Uri>[];
  String? popupAnswer;
  MiniAppPopup? popup;
  @override
  void close() => closed = true;
  @override
  Future<void> openLink(Uri url) async => links.add(url);
  @override
  Future<String?> showPopup(MiniAppPopup p) async {
    popup = p;
    return popupAnswer;
  }
}

void main() {
  group('telegramLaunchUrl', () {
    test('keeps what Telegram signed and adds version, platform and theme', () {
      final u = telegramLaunchUrl(
        'https://app.example/x?y=1#tgWebAppData=user%3D1%26hash%3Dab',
        theme: {'bg_color': '#ffffff'},
      );
      final hash = u.substring(u.indexOf('#') + 1);
      final p = Uri.splitQueryString(hash);
      expect(u.startsWith('https://app.example/x?y=1#'), isTrue);
      expect(p['tgWebAppData'], 'user=1&hash=ab');
      expect(p['tgWebAppVersion'], miniAppVersion);
      expect(p['tgWebAppPlatform'], 'web');
      expect(p['tgWebAppThemeParams'], '{"bg_color":"#ffffff"}');
    });

    test('does not override parameters the address has', () {
      final u = telegramLaunchUrl(
        'https://a.b/#tgWebAppData=d&tgWebAppVersion=9.0&tgWebAppPlatform=ios&tgWebAppThemeParams=%7B%7D',
        theme: {'bg_color': '#000000'},
      );
      final p = Uri.splitQueryString(u.substring(u.indexOf('#') + 1));
      expect(p['tgWebAppVersion'], '9.0');
      expect(p['tgWebAppPlatform'], 'ios');
      expect(p['tgWebAppThemeParams'], '{}');
    });

    test('an address with no hash gets one', () {
      final u = telegramLaunchUrl('https://a.b/', theme: const {});
      expect(u, contains('#tgWebAppVersion='));
    });
  });

  test('theme params come from the colour scheme', () {
    final p = telegramThemeParams(ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal)));
    expect(p['bg_color'], matches(RegExp(r'^#[0-9a-f]{6}$')));
    expect(
      p.keys,
      containsAll([
        'text_color',
        'hint_color',
        'link_color',
        'button_color',
        'button_text_color',
        'secondary_bg_color',
      ]),
    );
  });

  group('MiniAppState', () {
    late _Host host;
    late List<(String, Object?)> sent;
    late MiniAppState s;
    setUp(() {
      host = _Host();
      sent = [];
      s = MiniAppState(host: host, send: (t, d) => sent.add((t, d)), theme: () => {'bg_color': '#123456'});
    });

    test('ready, main button, back button, colours', () {
      s.onEvent('web_app_ready', null);
      s.onEvent('web_app_setup_main_button', {
        'is_visible': true,
        'is_active': true,
        'text': ' Pay ',
        'color': '#ff0000',
        'text_color': '#ffffff',
        'is_progress_visible': false,
      });
      s.onEvent('web_app_setup_back_button', {'is_visible': true});
      s.onEvent('web_app_set_header_color', {'color': '#112233'});
      s.onEvent('web_app_set_background_color', {'color': 'bad'});
      expect(s.ready, isTrue);
      expect(s.main.visible, isTrue);
      expect(s.main.text, 'Pay');
      expect(s.main.color, const Color(0xFFFF0000));
      expect(s.backVisible, isTrue);
      expect(s.headerColor, const Color(0xFF112233));
      expect(s.backgroundColor, isNull);
    });

    test('button presses go to the page, unless the button is off', () {
      s.onEvent('web_app_setup_main_button', {'is_visible': true, 'is_active': false, 'text': 'x'});
      s.pressMain();
      expect(sent, isEmpty);
      s.onEvent('web_app_setup_main_button', {'is_visible': true, 'is_active': true, 'text': 'x'});
      s.pressMain();
      s.pressBack();
      expect(sent.map((e) => e.$1), ['main_button_pressed', 'back_button_pressed']);
    });

    test('theme and viewport requests are answered', () {
      s.setViewport(600, EdgeInsets.zero);
      s.onEvent('web_app_request_theme', null);
      s.onEvent('web_app_request_viewport', null);
      expect(sent[0].$1, 'theme_changed');
      expect((sent[0].$2! as Map)['theme_params'], {'bg_color': '#123456'});
      expect(sent[1].$1, 'viewport_changed');
      expect((sent[1].$2! as Map)['height'], 600);
    });

    test('close, links and tg links reach the host', () {
      s.onEvent('web_app_open_link', {'url': 'https://example.com/a'});
      s.onEvent('web_app_open_link', {'url': 'javascript:alert(1)'});
      s.onEvent('web_app_open_tg_link', {'path_full': '/somebot/app?startapp=1'});
      expect(host.links.map((u) => u.toString()), ['https://example.com/a', 'https://t.me/somebot/app?startapp=1']);
      s.onEvent('web_app_close', null);
      expect(host.closed, isTrue);
    });

    test('a popup answers with the chosen button, or nothing', () async {
      host.popupAnswer = 'yes';
      s.onEvent('web_app_open_popup', {
        'title': 'T',
        'message': 'M',
        'buttons': [
          {'id': 'yes', 'type': 'ok'},
          {'id': 'no', 'type': 'cancel'},
        ],
      });
      await Future<void>.delayed(Duration.zero);
      expect(sent.single.$1, 'popup_closed');
      expect(sent.single.$2, {'button_id': 'yes'});
      expect(host.popup!.buttons.length, 2);
      sent.clear();
      host.popupAnswer = null;
      s.onEvent('web_app_open_popup', {'message': 'M'});
      await Future<void>.delayed(Duration.zero);
      expect(sent.single.$1, 'popup_closed');
      expect(sent.single.$2, isEmpty);
    });

    test('what is not built is refused so the page does not wait', () {
      s.onEvent('web_app_open_invoice', {'slug': 'abc'});
      s.onEvent('web_app_invoke_custom_method', {'req_id': 'r1', 'method': 'getStorageValues'});
      s.onEvent('web_app_request_write_access', null);
      s.onEvent('web_app_start_accelerometer', null);
      expect(sent.map((e) => e.$1), [
        'invoice_closed',
        'custom_method_invoked',
        'write_access_requested',
        'accelerometer_failed',
      ]);
      expect((sent[1].$2! as Map)['req_id'], 'r1');
      expect((sent[2].$2! as Map)['status'], 'cancelled');
    });

    test('an event nobody knows is ignored', () {
      s.onEvent('web_app_check_media_access', {'shim_installed': true});
      s.onEvent('whatever', 3);
      expect(sent, isEmpty);
    });

    test('closing behaviour and fullscreen', () {
      s.onEvent('web_app_setup_closing_behavior', {'need_confirmation': true});
      expect(s.closeConfirm, isTrue);
      s.onEvent('web_app_request_fullscreen', null);
      expect(s.fullscreen, isTrue);
      expect(sent.last.$1, 'fullscreen_changed');
      expect(sent.last.$2, {'is_fullscreen': true});
    });
  });

  group('telegramMiniAppLink', () {
    String? l(String u) => telegramMiniAppLink(Uri.parse(u));
    test('direct and main mini app links', () {
      expect(l('https://t.me/durgerkingbot/menu'), 'durgerkingbot/menu');
      expect(l('https://t.me/durgerkingbot/menu?startapp=a%20b'), 'durgerkingbot/menu?startapp=a+b');
      expect(l('https://t.me/mybot?startapp=x&mode=compact'), 'mybot?startapp=x');
      expect(l('https://t.me/mybot?startapp'), 'mybot?startapp=');
    });
    test('everything else is not a mini app', () {
      expect(l('https://t.me/mybot'), isNull);
      expect(l('https://t.me/mybot?start=1'), isNull);
      expect(l('https://t.me/channel/123'), isNull);
      expect(l('https://t.me/c/123/4'), isNull);
      expect(l('https://t.me/joinchat/abc'), isNull);
      expect(l('https://t.me/addstickers/pack'), isNull);
      expect(l('https://t.me/+AbCdEf'), isNull);
      expect(l('https://example.com/mybot/app'), isNull);
      expect(l('ftp://t.me/mybot/app'), isNull);
    });
  });
}
