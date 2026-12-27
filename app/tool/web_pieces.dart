import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Cuts the large files of a web build into small pieces and tells
/// `flutter_bootstrap.js`, which puts them together again, where they are.
///
/// Run after `flutter build web`, from `app/`:
/// `dart run tool/web_pieces.dart build/web`. Without it the app still works,
/// each file then being one download that Flutter does not try twice.
void main(List<String> arguments) {
  final web = Directory(arguments.isEmpty ? 'build/web' : arguments.first);
  final count = cutWebBuild(web);
  stdout.writeln('web_pieces: $count pieces in ${web.path}/pieces');
}

/// What the page needs before it can draw anything.
const webStartFiles = [
  'main.dart.js',
  'canvaskit/canvaskit.js',
  'canvaskit/canvaskit.wasm',
  'canvaskit/chromium/canvaskit.js',
  'canvaskit/chromium/canvaskit.wasm',
];

const _placeholder = '{/* pieces */}';

/// Cuts the start files under [web] into pieces of at most [pieceBytes], and
/// returns how many there are.
int cutWebBuild(Directory web, {int pieceBytes = 512 * 1024}) {
  final bootstrap = File('${web.path}/flutter_bootstrap.js');
  final script = bootstrap.readAsStringSync();
  if (!script.contains(_placeholder)) {
    throw StateError('${bootstrap.path} has no place for the pieces: build the web app again first.');
  }
  final folder = Directory('${web.path}/pieces');
  if (folder.existsSync()) folder.deleteSync(recursive: true);
  folder.createSync();

  final gzip = GZipCodec(level: 9);
  final list = <String, List<Object>>{};
  for (final path in webStartFiles) {
    final bytes = File('${web.path}/$path').readAsBytesSync();
    list[path] = [
      for (var start = 0; start < bytes.length; start += pieceBytes)
        () {
          final piece = Uint8List.sublistView(bytes, start, (start + pieceBytes).clamp(0, bytes.length));
          final name = 'pieces/${sha256.convert(piece).toString().substring(0, 20)}.bin';
          File('${web.path}/$name').writeAsBytesSync(piece);
          File('${web.path}/$name.gz').writeAsBytesSync(gzip.encode(piece));
          return [name, piece.length];
        }(),
    ];
  }
  bootstrap.writeAsStringSync(script.replaceFirst(_placeholder, jsonEncode(list)));
  return list.values.fold(0, (sum, pieces) => sum + pieces.length);
}
