import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buddy/src/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty body is sent as {} so Decode and signatures match the node', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final done = Completer<String>();
    final subscription = server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      request.response.write('{"ok":true}');
      await request.response.close();
      done.complete(body);
    });
    final client = BuddyApiClient(baseUrl: 'http://127.0.0.1:${server.port}');
    try {
      await client.call('auth', 'config');
      expect(await done.future, '{}');
    } finally {
      client.dispose();
      await subscription.cancel();
      await server.close(force: true);
    }
  });

  test('explicit request timeout supports a long action without changing other deadlines', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <HttpRequest>[];
    final arrived = Completer<void>();
    final subscription = server.listen((request) {
      requests.add(request);
      if (requests.length == 2) arrived.complete();
    });
    final client = BuddyApiClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      timeout: const Duration(milliseconds: 100),
    );
    try {
      await expectLater(
        client.call('workflow', 'cancel'),
        throwsA(isA<ApiException>().having((error) => error.code, 'code', 'TIMEOUT')),
      );
      final longer = client.call('workflow', 'resume', requestTimeout: const Duration(seconds: 3));
      await arrived.future;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      requests.last.response.headers.contentType = ContentType.json;
      requests.last.response.write('{"ok":true}');
      await requests.last.response.close();
      expect((await longer).ok, true);
      expect(client.timeout, const Duration(milliseconds: 100));
    } finally {
      client.dispose();
      await subscription.cancel();
      await server.close(force: true);
    }
  });

  group('a proxy failure in front of the node', () {
    const page = '<!DOCTYPE html><html><head><title>Upstream Error - Internal Server Error</title></head></html>';

    test('is not shown as the error text', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final sub = server.listen((r) async {
        r.response.statusCode = 500;
        r.response.headers.contentType = ContentType.html;
        r.response.write(page);
        await r.response.close();
      });
      final client = BuddyApiClient(baseUrl: 'http://127.0.0.1:${server.port}');
      try {
        await expectLater(
          client.call('messenger', 'send'),
          throwsA(isA<ApiException>().having((e) => e.message, 'message', isNot(contains('<')))),
        );
      } finally {
        client.dispose();
        await sub.cancel();
        await server.close(force: true);
      }
    });

    test('tells the proxy from the node: the node always answers in JSON', () {
      expect(BuddyApiClient.isEdgeFailure(500, page), true);
      expect(BuddyApiClient.isEdgeFailure(502, '{}'), true);
      expect(BuddyApiClient.isEdgeFailure(500, ''), true);
      expect(
        BuddyApiClient.isEdgeFailure(500, '{"error":"INTERNAL: boom","code":"INTERNAL"}'),
        false,
        reason: 'the node\'s own error is final',
      );
      expect(BuddyApiClient.isEdgeFailure(403, page), false);
      expect(BuddyApiClient.isEdgeFailure(200, page), false);
    });
  });
}
