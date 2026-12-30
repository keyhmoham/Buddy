import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/network/cached_image_io.dart';

// A 1x1 PNG.
final _png = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Future<ImageInfo> _resolve(ImageProvider p) {
  final c = Completer<ImageInfo>();
  final s = p.resolve(ImageConfiguration.empty);
  late ImageStreamListener l;
  l = ImageStreamListener(
    (i, _) {
      c.complete(i);
      s.removeListener(l);
    },
    onError: (e, st) {
      c.completeError(e, st);
      s.removeListener(l);
    },
  );
  s.addListener(l);
  return c.future;
}

void main() {
  late Directory dir;
  late HttpServer server;
  var mode = 'ok';
  var hits = 0;
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // flutter_test answers every request 400 otherwise
    dir = await Directory.systemTemp.createTemp('img-dec');
    cachedImageDirectory = () async => dir;
    hits = 0;
    mode = 'ok';
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      hits++;
      final r = req.response;
      r.headers.set('Content-Type', 'image/png');
      r.headers.set('Cache-Control', 'private, no-store');
      r.headers.set('Content-Disposition', 'inline');
      r.headers.set('Access-Control-Allow-Origin', '*');
      if (mode == 'empty') {
        await r.close(); // what the spool bug sent: 200 and no bytes
        return;
      }
      r.add(_png); // no Content-Length: chunked, like a photo of unknown size
      await r.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  testWidgets('a photo streamed without a length decodes, with and without a width', (t) async {
    await t.runAsync(() async {
      final url = 'http://127.0.0.1:${server.port}/v1/messenger/media/abc?token=t';
      expect((await _resolve(cachedNetworkImage(url))).image.width, 1);
      expect((await _resolve(cachedNetworkImage(url, cacheWidth: 300))).image.width, 1);
      expect(hits, 1);
    });
  });

  testWidgets('an empty answer is not kept: the next try reads the node again and works', (t) async {
    await t.runAsync(() async {
      final url = 'http://127.0.0.1:${server.port}/v1/messenger/media/empty1?token=t';
      mode = 'empty';
      await expectLater(_resolve(cachedNetworkImage(url)), throwsA(anything));
      mode = 'ok';
      expect((await _resolve(cachedNetworkImage(url))).image.width, 1);
    });
    t.takeException(); // the image stream also reports the failure to the framework
  });
}
