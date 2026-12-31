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

  test('the legal and help pages are there, with their parts, and both hosts answer for them', () {
    final landing = File('deploy/landing.conf.template').readAsStringSync();
    final app = File('deploy/nginx.conf').readAsStringSync();
    final index = File('landing/index.html').readAsStringSync();
    for (final name in ['privacy', 'terms', 'support', 'how-it-works', 'pricing']) {
      final page = File('landing/$name.html').readAsStringSync();
      for (final m in RegExp(r'(?:src|href)="([^"#:?]+\.\w+)"').allMatches(page)) {
        expect(File('landing/${m[1]}').existsSync(), isTrue, reason: '$name.html asks for ${m[1]}');
      }
      expect(index, contains('href="$name.html"'));
      expect(landing, contains(RegExp('[(|]$name[|)]')), reason: 'the landing host sends /$name to the app');
    }
    for (final name in ['privacy', 'terms', 'support']) {
      expect(app, contains(RegExp('[(|]$name[|)]')), reason: 'the app host shows the app at /$name');
    }
  });
}
