import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'account_scope.dart';

/// Where file bytes are kept; tests point it at a temporary folder.
@visibleForTesting
Future<Directory> Function() blobCacheRoot = () async => Directory('${(await getTemporaryDirectory()).path}/buddy_files');

const _budgetBytes = 300 * 1024 * 1024;

/// The bytes of files opened in rooms and chats, kept on this device's *temporary* storage (the system may
/// clear it; it is trimmed to a budget) and per account: a file one account opened is never served to
/// another, and a sign-out deletes the account's folder. Files are immutable by id, so nothing is revalidated.
///
/// This is deliberately not the offline database: media is not stored permanently.
class BlobCache {
  BlobCache._();

  static bool _hooked = false;
  static final _trimmed = <String>{};

  static Future<Directory> _dir() async {
    if (!_hooked) {
      _hooked = true;
      AccountScope.onWipe((folder) async {
        final d = Directory('${(await blobCacheRoot()).path}/$folder');
        if (await d.exists()) await d.delete(recursive: true);
      });
    }
    final d = Directory('${(await blobCacheRoot()).path}/${AccountScope.folder}');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static String _name(String key) => sha256.convert(key.codeUnits).toString();

  static Future<Uint8List?> get(String key) async {
    try {
      final f = File('${(await _dir()).path}/${_name(key)}');
      if (!await f.exists()) return null;
      unawaited(f.setLastModified(DateTime.now()).catchError((Object _) => f));
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  static Future<void> put(String key, Uint8List bytes) async {
    try {
      if (bytes.length > _budgetBytes ~/ 4) return;
      final d = await _dir();
      final f = File('${d.path}/${_name(key)}');
      final part = File('${f.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(f.path);
      if (_trimmed.add(d.path)) unawaited(_trim(d));
    } catch (_) {}
  }

  static Future<void> _trim(Directory dir) async {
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
}
