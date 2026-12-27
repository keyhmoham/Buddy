import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/web_pieces.dart';

void main() {
  late Directory web;

  setUp(() {
    web = Directory.systemTemp.createTempSync('web_pieces');
    File('web/flutter_bootstrap.js').copySync('${web.path}/flutter_bootstrap.js');
    for (final (i, path) in webStartFiles.indexed) {
      File('${web.path}/$path')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.generate(2500 + i, (n) => (n * (i + 3)) % 251));
    }
  });

  tearDown(() => web.deleteSync(recursive: true));

  Map<String, dynamic> listed() {
    final script = File('${web.path}/flutter_bootstrap.js').readAsStringSync();
    return jsonDecode(RegExp(r'const pieces = (\{.*\});').firstMatch(script)!.group(1)!) as Map<String, dynamic>;
  }

  test('the pieces of a start file are the file', () {
    final count = cutWebBuild(web, pieceBytes: 1000);
    expect(count, webStartFiles.length * 3);

    final list = listed();
    expect(list.keys, webStartFiles);
    for (final path in webStartFiles) {
      final whole = BytesBuilder();
      for (final entry in (list[path] as List).cast<List<dynamic>>()) {
        final [name as String, size as int] = entry;
        final bytes = File('${web.path}/$name').readAsBytesSync();
        expect(bytes.length, size);
        expect(gzip.decode(File('${web.path}/$name.gz').readAsBytesSync()), bytes, reason: 'what nginx sends');
        whole.add(bytes);
      }
      expect(whole.takeBytes(), File('${web.path}/$path').readAsBytesSync());
    }
  });

  test('a changed file gets new names only for the pieces that changed', () {
    cutWebBuild(web, pieceBytes: 1000);
    final before = listed()['main.dart.js'] as List;

    File('web/flutter_bootstrap.js').copySync('${web.path}/flutter_bootstrap.js');
    final main = File('${web.path}/main.dart.js');
    main.writeAsBytesSync(main.readAsBytesSync()..[2400] ^= 1);
    cutWebBuild(web, pieceBytes: 1000);
    final after = listed()['main.dart.js'] as List;

    expect(after.take(2), before.take(2));
    expect(after.last, isNot(before.last));
  });

  test('a page that was cut already is refused, not cut twice', () {
    cutWebBuild(web, pieceBytes: 1000);
    expect(() => cutWebBuild(web, pieceBytes: 1000), throwsStateError);
  });

  test('the image cuts the build, nginx keeps the pieces, and the page asks again for its first script', () {
    expect(File('Dockerfile').readAsStringSync(), contains('RUN dart run tool/web_pieces.dart build/web'));
    expect(
      File('deploy/nginx.conf').readAsStringSync(),
      matches(RegExp(r'location /pieces/ \{\s+gzip_static on;\s+add_header Cache-Control "[^"]*immutable"')),
    );
    // The tag install-web-export.sh looks for, with the script that watches it right behind.
    expect(
      File('web/index.html').readAsStringSync(),
      matches(RegExp(r'<script src="flutter_bootstrap\.js" async></script>\s+<script>\s+// A connection that drops')),
    );
  });
}
