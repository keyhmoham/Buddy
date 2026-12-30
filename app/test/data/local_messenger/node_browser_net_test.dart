import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/data/local_messenger/node_browser_net.dart';
import 'package:tooti/src/data/local_messenger/protocol.dart';

class _NoSockets implements DeviceNet {
  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) => throw StateError('the device network must stay unused');
  @override
  DeviceSocket openSocket(String url, List<String>? protocols) => throw StateError('no sockets');
}

void main() {
  const via = PluginVia('claude.ai', 'sessionKey');

  test('a request is passed to the node as a path, with the session split from the cookie header', () async {
    final seen = <Map<String, Object?>>[];
    final net = NodeBrowserNet(_NoSockets(), via, (
      site,
      method,
      path, {
      Map<String, String> headers = const {},
      String? body,
      String? accept,
      String? session,
    }) async {
      seen.add({
        'site': site,
        'method': method,
        'path': path,
        'headers': headers,
        'body': body,
        'accept': accept,
        'session': session,
      });
      return (status: 200, body: 'data: {"type":"completion","completion":"hi"}\n', contentType: 'text/event-stream');
    });
    final r = await net.fetch(
      'https://claude.ai/api/organizations/o1/chat_conversations/c1/completion?x=1',
      method: 'POST',
      headers: {
        'cookie': 'sessionKey=sk-ant-abc',
        'content-type': 'application/json',
        'user-agent': 'x',
        'accept': 'text/event-stream',
      },
      body: Uint8List.fromList(utf8.encode('{"prompt":"hi"}')),
      timeout: const Duration(seconds: 5),
    );
    expect(r.status, 200);
    expect(utf8.decode(r.body), contains('completion'));
    expect(r.headers['content-type'], 'text/event-stream');
    expect(seen.single['site'], 'claude.ai');
    expect(seen.single['path'], '/api/organizations/o1/chat_conversations/c1/completion?x=1');
    expect(seen.single['session'], 'sk-ant-abc');
    expect(seen.single['accept'], 'text/event-stream');
    expect(seen.single['body'], '{"prompt":"hi"}');
    expect(seen.single['headers'], {
      'content-type': 'application/json',
    }, reason: 'the cookie and user agent go no further');
  });

  test('another host is refused before the node is asked', () async {
    final net = NodeBrowserNet(
      _NoSockets(),
      via,
      (
        site,
        method,
        path, {
        Map<String, String> headers = const {},
        String? body,
        String? accept,
        String? session,
      }) async => fail('the node must not be asked'),
    );
    expect(
      () => net.fetch(
        'https://evil.example/api/x',
        method: 'GET',
        headers: const {},
        timeout: const Duration(seconds: 1),
      ),
      throwsStateError,
    );
    expect(
      () => net.fetch('http://claude.ai/api/x', method: 'GET', headers: const {}, timeout: const Duration(seconds: 1)),
      throwsStateError,
    );
  });
}
