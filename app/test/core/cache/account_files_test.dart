import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:tooti/src/core/cache/account_files_io.dart';
import 'package:tooti/src/core/cache/account_scope.dart';
import 'package:tooti/src/core/cache/cache_backend.dart';
import 'package:tooti/src/core/cache/read_cache.dart';

void main() {
  late Directory storage;
  late ReadCache cache;

  setUp(() {
    storage = Directory.systemTemp.createTempSync('tooti_files');
    temporaryStorage = () async => storage;
    cache = ReadCache(SembastBackend(factory: newDatabaseFactoryMemory(), location: (n) => n));
    addTearDown(() => storage.deleteSync(recursive: true));
  });

  Future<File> keep(String account, String name) async {
    final folder = Directory('${storage.path}/messenger_images/${AccountScope.folderOf(account)}')
      ..createSync(recursive: true);
    return File('${folder.path}/$name')..writeAsBytesSync(List.filled(1000, 1));
  }

  test('clearing forgets the pictures of the account, and only its own', () async {
    final mine = await keep('alice', 'a'), other = await keep('bob', 'b');
    cache.bind('alice');
    expect(await cache.size('alice'), greaterThanOrEqualTo(1000));
    await cache.empty('alice');
    expect(mine.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
    expect(await AccountFiles.size('alice'), 0);
  });

  test('a sign-out also deletes files opened in an earlier run', () async {
    cache.bind('alice');
    final mine = await keep('alice', 'a');
    await cache.wipe('alice');
    expect(mine.existsSync(), isFalse);
  });
}
