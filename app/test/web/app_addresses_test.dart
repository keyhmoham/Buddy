import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/router/app_place.dart';
import 'package:tooti/src/app/router/over_pages.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

/// The web server answers an address of the app with the app, also one that
/// ends like a file, and a file of the build with that file or not at all.
void main() {
  final config = File('deploy/nginx.conf').readAsStringSync();
  final files = [
    for (final m in RegExp(r'^ *location ~\* (\S+) \{', multiLine: true).allMatches(config))
      RegExp(m[1]!, caseSensitive: false),
  ];
  bool isFile(String address) => files.any((f) => f.hasMatch(Uri.decodeComponent(Uri.parse(address).path)));

  test('an address that ends like a file is still a page', () {
    expect(files, hasLength(4));
    for (final name in ['node.js', 'logo.png', 'draw.svg', 'x.wasm', 'font.ttf']) {
      expect(isFile(AppPaths.agent('', name: name)), isFalse, reason: name);
      expect(isFile(AppPaths.messengerChat('matrix', '!room:$name')), isFalse, reason: name);
    }
  });

  test('a file of the build is not answered with a page', () {
    for (final file in [
      '/main.dart.js',
      '/main.dart.js_12.part.js',
      '/favicon.png',
      '/icons/Icon-192.png',
      '/canvaskit/chromium/canvaskit.wasm',
      '/assets/assets/fonts/Vazirmatn.ttf',
      '/welcome/img/chats.webp',
    ]) {
      expect(isFile(file), isTrue, reason: file);
    }
  });

  test('no page starts with what the server keeps for itself', () {
    final kept = RegExp('^/(v1|fed|healthz|_tooti|welcome|assets|canvaskit|icons|pieces)');
    expect([
      for (final path in [for (final s in AppSection.values) s.path, for (final page in overPages()) '/${page.path}'])
        if (kept.hasMatch(path)) path,
    ], isEmpty);
  });
}
