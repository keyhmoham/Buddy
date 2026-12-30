import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:tooti/src/data/services/remote_browser.dart';
import 'package:tooti/src/domain/models/gateway_exception.dart';
import 'package:tooti/src/domain/models/messenger_login.dart';
import 'package:tooti/src/features/messengers/presentation/login/remote_window.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

// ignore_for_file: close_sinks
class _FakeSocket extends StreamChannelMixin<dynamic> implements WebSocketChannel {
  final incoming = StreamController<dynamic>();
  final sent = <String>[];
  Object? readyError;
  late final _sink = _Sink(sent);

  @override
  Stream<dynamic> get stream => incoming.stream;
  @override
  WebSocketSink get sink => _sink;
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;
  @override
  String? get protocol => null;
  @override
  Future<void> get ready async {
    if (readyError != null) throw readyError!;
  }
}

class _Sink implements WebSocketSink {
  _Sink(this.sent);
  final List<String> sent;
  @override
  void add(dynamic data) => sent.add('$data');
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<dynamic> stream) async {}
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
  @override
  Future<void> get done async {}
}

void main() {
  test('wire helpers', () {
    expect(
      windowUrl('https://node.example/', '/v1/messenger/browser/s1', 'a b'),
      'wss://node.example/v1/messenger/browser/s1?ticket=a+b',
    );
    expect(windowUrl('http://localhost:8080', '/p', 't'), 'ws://localhost:8080/p?ticket=t');
    expect(windowSize(100), (w: 320, h: 400));
    expect(windowSize(900), (w: 900, h: 648));
    expect(windowSize(5000, 5000), (w: 1280, h: 1000));
    final p = toRemote(50, 100, width: 100, height: 200, remoteW: 1000, remoteH: 720);
    expect((p.x, p.y), (500.0, 360.0));
    expect(toRemote(-5, 9999, width: 100, height: 200, remoteW: 1000, remoteH: 720), (x: 0.0, y: 720.0));
    expect(modifiers(alt: true, shift: true), 9);
    expect(readStatus('{"t":"status","status":{"state":"done","w":300,"h":500}}')?.state, 'done');
    expect(readStatus('{"t":"other"}'), isNull);
    expect(readStatus('nope'), isNull);
    expect(statusLine(null, 'X'), 'Opening X…');
    expect(statusLine(const BrowserStatus(state: 'failed', reason: 'gone'), 'X'), 'gone');
    expect(jsonDecode(keyMessage('down', 'Enter', vk: 13)), containsPair('text', '\r'));
    expect(jsonDecode(textMessage('a' * 3000))['text'].length, 2000);
  });

  testWidgets('the window draws frames, sends input, and hands over the session when the node says done', (
    tester,
  ) async {
    final socket = _FakeSocket();
    BrowserSession? done;
    var asked = 0;
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RemoteWindow(
              networkName: 'Google',
              open: (w, h) async {
                asked++;
                return const BrowserSession(
                  session: 's1',
                  url: 'wss://node.test/b?ticket=t',
                  status: BrowserStatus(state: 'waiting', width: 400, height: 600, host: 'accounts.google.com'),
                );
              },
              connect: (uri) {
                expect(uri.toString(), 'wss://node.test/b?ticket=t');
                return socket;
              },
              onDone: (s) => done = s,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(asked, 1);
    expect(find.textContaining('accounts.google.com'), findsOneWidget);

    // A tap is a click (move, down, up) at the scaled position.
    final box = tester.getRect(find.byKey(const ValueKey('remote-window')));
    final g = await tester.startGesture(box.center);
    await g.up();
    await tester.pump();
    final types = [for (final m in socket.sent) (jsonDecode(m) as Map)['type']];
    expect(types, ['move', 'down', 'up']);
    final down = jsonDecode(socket.sent[1]) as Map;
    expect(down['x'], closeTo(200, 1));
    expect(down['y'], closeTo(300, 1));

    await tester.tap(find.byKey(const ValueKey('remote-force')));
    expect(socket.sent.last, forceMessage);

    // A frame (any bytes the image decoder will refuse are fine: the widget keeps going).
    socket.incoming.add(Uint8List.fromList([1, 2, 3]));
    socket.incoming.add('{"t":"status","status":{"state":"done","w":400,"h":600}}');
    await tester.pump();
    await tester.pump();
    expect(done?.session, 's1');
    tester.takeException(); // the placeholder bytes are not a JPEG
    await socket.incoming.close();
  });

  testWidgets('a refusal to open is shown, and paste stays available', (tester) async {
    var pasted = false;
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RemoteWindow(
              networkName: 'Google',
              open: (w, h) async => throw const GatewayException(
                'unavailable',
                'This node has no browser to sign in with. Paste the cookies instead.',
              ),
              onDone: (_) {},
              onCancel: () {},
              onPaste: () => pasted = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('no browser to sign in with'), findsOneWidget);
    expect(find.byKey(const ValueKey('remote-force')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('remote-paste')));
    expect(pasted, isTrue);
  });

  Future<void> pumpWindow(WidgetTester tester, _FakeSocket socket, {Future<String> Function(Uri)? probe}) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RemoteWindow(
              networkName: 'Facebook',
              open: (w, h) async => const BrowserSession(
                session: 's1',
                url: 'wss://node.test/b?ticket=t',
                status: BrowserStatus(state: 'starting', width: 400, height: 600),
              ),
              connect: (_) => socket,
              probe: probe,
              onDone: (_) {},
              onCancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a socket the proxy or node refuses says so instead of a spinner', (tester) async {
    final socket = _FakeSocket()..readyError = Exception('WebSocket connection failed');
    Uri? probed;
    await pumpWindow(
      tester,
      socket,
      probe: (u) async {
        probed = u;
        return '403 {"error":"this sign-in window is not open for you","code":"permission"}';
      },
    );
    await tester.pump();
    await tester.pump();
    expect(probed.toString(), 'https://node.test/b?ticket=probe');
    expect(find.textContaining('only the WebSocket is stopped'), findsOneWidget);
    expect(find.byKey(const ValueKey('remote-detail')), findsOneWidget);
    expect(find.textContaining('could not be opened'), findsOneWidget);
    expect(find.textContaining('WebSocket upgrades'), findsOneWidget);
    await socket.incoming.close();
  });

  testWidgets('a window that connects but never gets a picture says so after 20 seconds', (tester) async {
    final socket = _FakeSocket();
    await pumpWindow(tester, socket);
    expect(find.byKey(const ValueKey('remote-detail')), findsNothing);
    await tester.pump(const Duration(seconds: 21));
    expect(find.textContaining('no picture for 20 s'), findsOneWidget);
    await socket.incoming.close();
    await tester.pump();
  });
}
