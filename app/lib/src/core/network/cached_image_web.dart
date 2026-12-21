import 'dart:io' show File;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'fetch_retry.dart';
import 'image_load_error.dart';

/// A chat's picture in a browser. The node streams it from the person's messenger network and says `no-store`, so the browser
/// keeps nothing, and Flutter's own network image fails for good on the first hiccup. This one asks a few at a time and
/// tries again when the node is busy.
ImageProvider cachedNetworkImage(String url, {int? cacheWidth}) {
  final base = _WebImage(url);
  return cacheWidth == null ? base : ResizeImage(base, width: cacheWidth);
}

/// A browser keeps its own HTTP cache; there is no file to hand a player.
Future<File?> localMedia(String url, {required int maxBytes, bool wait = true}) async => null;

@immutable
class _WebImage extends ImageProvider<_WebImage> {
  const _WebImage(this.url);

  final String url;

  @override
  Future<_WebImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_WebImage>(this);

  @override
  ImageStreamCompleter loadImage(_WebImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1.0, debugLabel: 'messenger image');

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    // A picture the node cut short arrives as a clean but truncated answer: it fails to decode, so that is tried again too.
    Object? last;
    for (var i = 0; i < 3; i++) {
      if (i > 0) await Future<void>.delayed(Duration(milliseconds: 500 * i));
      final http.Response resp;
      try {
        resp = await getWithRetry(url, limit: true);
      } catch (e) {
        last = ImageLoadError(url, 0, '$e');
        continue;
      }
      if (resp.statusCode != 200) {
        last = ImageLoadError(url, resp.statusCode, 'HTTP ${resp.statusCode}');
        if (resp.statusCode == 404 || resp.statusCode == 401 || resp.statusCode == 403) break;
        continue;
      }
      if (resp.bodyBytes.isEmpty) {
        last = ImageLoadError(url, 200, 'empty answer');
        continue;
      }
      try {
        return await decode(await ui.ImmutableBuffer.fromUint8List(resp.bodyBytes));
      } catch (e) {
        last = ImageLoadError(url, 200, 'cannot decode ${resp.bodyBytes.length} bytes: $e');
      }
    }
    throw last!;
  }

  @override
  bool operator ==(Object other) => other is _WebImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
