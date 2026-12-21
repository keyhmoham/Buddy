import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../cache/account_scope.dart';
import 'fetch_retry.dart';

/// Where cached pictures are kept; tests point it at a temporary folder.
@visibleForTesting
Future<Directory> Function() cachedImageDirectory = () async {
  final root = '${(await getTemporaryDirectory()).path}/messenger_images';
  _hookWipe(root);
  // One folder per account: what one account opened is never served to another, and sign-out deletes it.
  return Directory('$root/${AccountScope.folder}');
};

bool _hooked = false;
void _hookWipe(String root) {
  if (_hooked) return;
  _hooked = true;
  AccountScope.onWipe((folder) async {
    final d = Directory('$root/$folder');
    if (await d.exists()) await d.delete(recursive: true);
  });
  // Before pictures were kept per account they lay loose in the root: nobody's, so nobody keeps them.
  unawaited(() async {
    try {
      final r = Directory(root);
      if (!await r.exists()) return;
      await for (final e in r.list()) {
        if (e is File) await e.delete();
      }
    } catch (_) {}
  }());
}

/// The disk cache is trimmed to about this much when the app first uses it.
const _budgetBytes = 400 * 1024 * 1024;

/// A picture of a messenger chat (a photo, a sticker, an avatar) read from the node once and then from this device's disk.
///
/// The node streams a chat's media from its network on every request and says `no-store`, and Flutter's own
/// [NetworkImage] keeps nothing on disk, so without this every picture that left the in-memory image cache (scrolling
/// away, closing the chat, restarting the app) was fetched from the messenger network again.
ImageProvider cachedNetworkImage(String url, {int? cacheWidth}) {
  final base = _CachedImage(url);
  return cacheWidth == null ? base : ResizeImage(base, width: cacheWidth);
}

/// What identifies a picture: its address without the session token that rides in the query.
@visibleForTesting
String cacheKeyOf(String url) {
  final uri = Uri.parse(url);
  final query = Map<String, String>.of(uri.queryParameters)..remove('token');
  final stable = Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null, path: uri.path, queryParameters: query.isEmpty ? null : query);
  return sha256.convert(stable.toString().codeUnits).toString();
}

final Map<String, Future<File?>> _inflight = {};
http.Client? _client;
final Set<String> _trimmedDirs = {};

/// The file holding [url]'s bytes: from disk when it is there, else downloaded (once, however many widgets ask).
@visibleForTesting
Future<File?> cachedFileFor(String url, {http.Client? client, int? maxBytes}) {
  final key = cacheKeyOf(url);
  return _inflight[key] ??= _fetch(url, key, client ?? (_client ??= http.Client()), maxBytes).whenComplete(() {
    _inflight.remove(key); // (a block: returning the removed future would make this wait for itself)
  });
}

Future<File?> _fetch(String url, String key, http.Client client, int? maxBytes) async {
  Directory dir;
  try {
    dir = await cachedImageDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
  } catch (_) {
    return null; // no usable folder: the picture is read straight from the network
  }
  final file = File('${dir.path}/$key');
  if (await file.exists() && await file.length() > 0) {
    unawaited(file.setLastModified(DateTime.now()).catchError((Object _) => file));
    return file;
  }
  final resp = await client.send(http.Request('GET', Uri.parse(url)));
  if (resp.statusCode != 200) {
    await resp.stream.drain<void>();
    throw HttpException('HTTP ${resp.statusCode}', uri: Uri.parse(url));
  }
  if (maxBytes != null && (resp.contentLength ?? 0) > maxBytes) {
    unawaited(resp.stream.listen(null).cancel()); // too big to keep: the caller streams it from the node instead
    return null;
  }
  final part = File('${dir.path}/$key.part');
  final sink = part.openWrite();
  var seen = 0;
  try {
    await resp.stream.map((chunk) {
      seen += chunk.length;
      if (maxBytes != null && seen > maxBytes) throw const _TooBig();
      return chunk;
    }).pipe(sink);
  } on _TooBig {
    try {
      await part.delete();
    } catch (_) {}
    return null;
  } catch (_) {
    try {
      await part.delete();
    } catch (_) {}
    rethrow;
  }
  // An answer the node cut short (or an empty one) is not a picture: keeping it would show a broken image on every later open.
  final got = await part.length();
  final promised = resp.contentLength;
  if (got == 0 || (promised != null && got != promised)) {
    try {
      await part.delete();
    } catch (_) {}
    throw HttpException('incomplete picture ($got bytes)', uri: Uri.parse(url));
  }
  await part.rename(file.path);
  if (_trimmedDirs.add(dir.path)) {
    unawaited(_trim(dir));
  }
  return file;
}

class _TooBig implements Exception {
  const _TooBig();
}

/// Whether [url] is a chat's media streamed by the node: the only addresses whose bytes are kept on this device.
bool _isMessengerMedia(String url) => Uri.tryParse(url)?.path.contains('/v1/messenger/media/') ?? false;

/// A chat's video, sticker clip, voice message or animated sticker as a file on this device, for a player that can read one.
///
/// Kept like the pictures (per account, evictable, trimmed to a budget). With [wait] the file is downloaded first when it is not
/// there yet (for small things: stickers, GIFs, voice messages); without it, a file that is not there yet is fetched in the
/// background for next time and null is returned so the caller streams it now (for videos, which must start at once).
/// null also means: not a chat's media, larger than [maxBytes], or no usable folder.
Future<File?> localMedia(String url, {required int maxBytes, bool wait = true}) async {
  if (!_isMessengerMedia(url)) return null;
  try {
    final dir = await cachedImageDirectory();
    final f = File('${dir.path}/${cacheKeyOf(url)}');
    if (await f.exists() && await f.length() > 0) {
      unawaited(f.setLastModified(DateTime.now()).catchError((Object _) => f));
      return f;
    }
    if (!wait) {
      unawaited(cachedFileFor(url, maxBytes: maxBytes).then<void>((_) {}, onError: (Object _) {}));
      return null;
    }
    return await cachedFileFor(url, maxBytes: maxBytes);
  } catch (_) {
    return null;
  }
}

Future<void> _trim(Directory dir) async {
  try {
    final files = <(File, FileStat)>[];
    var total = 0;
    await for (final e in dir.list()) {
      if (e is! File || e.path.endsWith('.part')) continue;
      final st = await e.stat();
      files.add((e, st));
      total += st.size;
    }
    if (total <= _budgetBytes) return;
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    for (final (f, st) in files) {
      if (total <= _budgetBytes * 3 ~/ 4) break;
      await f.delete();
      total -= st.size;
    }
  } catch (_) {}
}

@immutable
class _CachedImage extends ImageProvider<_CachedImage> {
  const _CachedImage(this.url);

  final String url;

  @override
  Future<_CachedImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_CachedImage>(this);

  @override
  ImageStreamCompleter loadImage(_CachedImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1.0, debugLabel: 'messenger image');

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    File? file;
    // The node fails a request at random now and then (a busy network, a hiccup): ask again before giving up.
    for (var i = 0;; i++) {
      try {
        file = await cachedFileFor(url);
        break;
      } catch (_) {
        if (i >= 2) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 400 * (i + 1)));
      }
    }
    final Uint8List bytes;
    if (file != null) {
      bytes = await file.readAsBytes();
    } else {
      final resp = await getWithRetry(url);
      if (resp.statusCode != 200) throw HttpException('HTTP ${resp.statusCode}', uri: Uri.parse(url));
      bytes = resp.bodyBytes;
    }
    if (bytes.isEmpty) throw StateError('empty picture: $url');
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is _CachedImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
