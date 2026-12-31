import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// On its own host the landing page gives out only the files its nginx rules name; every other address goes to the
/// app. The logo was once missing there although the page asked for it.
void main() {
  test('every file the landing page asks for is there, and its own host serves it', () {
    final page = File('landing/index.html').readAsStringSync();
    final asked = RegExp(r'(?:src|href)="([^"#:]+\.\w+)"|url\(([^)#:]+)\)');
    final files = {for (final m in asked.allMatches(page)) (m[1] ?? m[2])!};
    expect(files, containsAll(['logo.png', 'favicon.png', 'apple-touch-icon.png', 'fonts/lalezar.ttf']));

    final rules = File('deploy/landing.conf.template').readAsStringSync();
    final served = [for (final m in RegExp(r'location ~ (\S+) \{').allMatches(rules)) RegExp(m[1]!)];
    for (final file in files) {
      expect(File('landing/$file').existsSync(), isTrue, reason: 'app/landing/$file');
      expect(served.any((rule) => rule.hasMatch('/$file')), isTrue, reason: '/$file goes to the app instead');
    }
  });
}
