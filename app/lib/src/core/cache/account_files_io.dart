import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'account_scope.dart';

/// The device's temporary storage; tests point it at a folder of their own.
@visibleForTesting
Future<Directory> Function() temporaryStorage = getTemporaryDirectory;

/// The pictures and files an account opened, kept outside the database: a
/// folder per account, so that what one opened is never served to another.
abstract final class AccountFiles {
  static const _pictures = 'messenger_images', _opened = 'buddy_files';

  static Future<Directory> _of(String kind, String folder) async =>
      Directory('${(await temporaryStorage()).path}/$kind/$folder');

  /// The signed-in account's pictures.
  static Future<Directory> pictures() => _of(_pictures, AccountScope.folder);

  /// The files the signed-in account opened.
  static Future<Directory> opened() => _of(_opened, AccountScope.folder);

  static Future<void> delete(String accountId) async {
    for (final kind in const [_pictures, _opened]) {
      final folder = await _of(kind, AccountScope.folderOf(accountId));
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }

  static Future<int> size(String accountId) async {
    var bytes = 0;
    for (final kind in const [_pictures, _opened]) {
      final folder = await _of(kind, AccountScope.folderOf(accountId));
      if (!await folder.exists()) continue;
      await for (final file in folder.list()) {
        bytes += (await file.stat()).size;
      }
    }
    return bytes;
  }
}
