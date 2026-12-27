import 'dart:io';

import 'package:buddy/src/core/network/cached_image_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('img-cache');
    cachedImageDirectory = () async => dir;
  });
  tearDown(() => dir.delete(recursive: true));

  test('the session token does not make a different picture', () {
    expect(
      cacheKeyOf('https://n/v1/messenger/media/abc?token=one'),
      cacheKeyOf('https://n/v1/messenger/media/abc?token=two'),
    );
    expect(
      cacheKeyOf('https://n/v1/messenger/media/abc?token=one'),
      isNot(cacheKeyOf('https://n/v1/messenger/media/abd?token=one')),
    );
  });

  test('a picture is fetched once and then read from disk, however many ask', () async {
    var hits = 0;
    final client = MockClient.streaming((req, _) async {
      hits++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return http.StreamedResponse(Stream.value([1, 2, 3, 4]), 200);
    });
    final url = 'https://n/v1/messenger/media/abc?token=t';
    final both = await Future.wait([cachedFileFor(url, client: client), cachedFileFor(url, client: client)]);
    expect(hits, 1, reason: 'two widgets asking at once share one download');
    expect(await both.first!.readAsBytes(), [1, 2, 3, 4]);
    final again = await cachedFileFor('https://n/v1/messenger/media/abc?token=other', client: client);
    expect(hits, 1, reason: 'the second time it comes from this device');
    expect(again!.path, both.first!.path);
  });

  test('a failed download leaves nothing behind and is tried again later', () async {
    var ok = false;
    final client = MockClient.streaming(
      (req, _) async =>
          ok ? http.StreamedResponse(Stream.value([9]), 200) : http.StreamedResponse(const Stream.empty(), 502),
    );
    const url = 'https://n/v1/messenger/media/zzz';
    await expectLater(cachedFileFor(url, client: client), throwsA(isA<HttpException>()));
    expect(dir.listSync(), isEmpty);
    ok = true;
    expect(await (await cachedFileFor(url, client: client))!.readAsBytes(), [9]);
  });

  test('an empty answer is not kept on disk', () async {
    var empty = true;
    final client = MockClient.streaming(
      (req, _) async => http.StreamedResponse(empty ? const Stream.empty() : Stream.value([7, 8]), 200),
    );
    const url = 'https://n/v1/messenger/media/e1';
    await expectLater(cachedFileFor(url, client: client), throwsA(isA<HttpException>()));
    expect(dir.listSync(), isEmpty);
    empty = false;
    expect(await (await cachedFileFor(url, client: client))!.readAsBytes(), [7, 8]);
  });

  group('chat media on this device', () {
    final big = List<int>.filled(5000, 1);
    test('a chat video or clip is kept by its cap and served from disk the second time', () async {
      var hits = 0;
      final client = MockClient.streaming((req, _) async {
        hits++;
        return http.StreamedResponse(Stream.value(big), 200);
      });
      const url = 'https://n/v1/messenger/media/clip1?token=t';
      expect(await cachedFileFor(url, client: client, maxBytes: 10000), isNotNull);
      expect(hits, 1);
      final f = await localMedia(url, maxBytes: 10000);
      expect(await f!.length(), 5000);
      expect(hits, 1, reason: 'kept: no second download');
    });

    test('a file over the cap is not kept and the caller streams it', () async {
      final client = MockClient.streaming((req, _) async => http.StreamedResponse(Stream.value(big), 200));
      expect(await cachedFileFor('https://n/v1/messenger/media/huge', client: client, maxBytes: 1000), isNull);
      expect(dir.listSync(), isEmpty);
    });

    test('only a chat\'s media is kept: files of rooms are left to their own paths', () async {
      expect(await localMedia('https://n/v1/files/abc/content?token=t', maxBytes: 100), isNull);
      expect(await localMedia('https://n/other.mp4', maxBytes: 100), isNull);
    });
  });
}
