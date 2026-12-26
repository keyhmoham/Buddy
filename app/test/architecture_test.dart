import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rules of `docs/architecture.md`, read from the imports: which layer may
/// use which, which part of the app may use which, and how large a file gets.
void main() {
  /// What each layer may import besides itself.
  const layers = {
    'core': <String>{},
    'domain': {'core'},
    'data': {'domain', 'core'},
    'design': {'core'},
    'elpian': {'design', 'core'},
    'shared': {'elpian', 'design', 'data', 'domain', 'core'},
    'features': {'shared', 'elpian', 'design', 'data', 'domain', 'core'},
    'app': {'features', 'shared', 'elpian', 'design', 'data', 'domain', 'core'},
  };

  /// The parts of the app, each may only use the ones before it.
  const features = [
    'tools',
    'routines',
    'files',
    'desk',
    'computer',
    'calls',
    'assistant',
    'voice',
    'conversation',
    'posts',
    'admin',
    'account',
    'agents',
    'gadgets',
    'themes',
    'auth',
    'store',
    'workspace',
    'desk_host',
    'messengers',
    'explore',
    'developer',
    'settings',
    'chats',
    'feed',
  ];

  final sources = {
    for (final f in Directory('lib/src').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart'))
        f.path.substring('lib/src/'.length): f.readAsLinesSync(),
  };
  final import = RegExp(
    r"""^(?:(?:import|export|part) |if \(dart\.[^)]*\) )'([^']+)'""",
  );

  /// The files of the app that [path] imports, seen from `lib/src`.
  Iterable<String> imports(String path) sync* {
    for (final line in sources[path]!) {
      final to = import.firstMatch(line.trimLeft())?[1];
      if (to == null || to.startsWith('dart:')) continue;
      if (to.startsWith('package:buddy/src/')) {
        yield to.substring('package:buddy/src/'.length);
      } else if (!to.startsWith('package:')) {
        yield Uri.parse(path).resolve(to).path;
      }
    }
  }

  Iterable<String> packages(String path) => [
    for (final line in sources[path]!)
      ?RegExp(r"^import 'package:(\w+)/").firstMatch(line)?[1],
  ];

  test('every file is in a layer', () {
    expect(sources.length, greaterThan(800));
    expect({for (final p in sources.keys) p.split('/').first}, {
      ...layers.keys,
    });
    expect({
      for (final p in sources.keys)
        if (p.startsWith('features/')) p.split('/')[1],
    }, features.toSet());
  });

  test('a layer uses only the ones below it', () {
    expect([
      for (final path in sources.keys)
        for (final to in imports(path))
          if (to.split('/').first case final layer
              when layer != path.split('/').first &&
                  layers.containsKey(layer) &&
                  !layers[path.split('/').first]!.contains(layer))
            '$path uses $to',
    ], isEmpty);
  });

  test('a feature uses only the ones before it', () {
    expect(
      [
        for (final path in sources.keys)
          if (path.startsWith('features/'))
            for (final to in imports(path))
              if (to.startsWith('features/') &&
                  features.indexOf(to.split('/')[1]) >
                      features.indexOf(path.split('/')[1]))
                '$path uses $to',
      ],
      isEmpty,
      reason: 'go to a page of a later feature through AppRoutes',
    );
  });

  test('data and rules of a feature do not know its pages', () {
    expect([
      for (final path in sources.keys)
        if (RegExp(r'^features/\w+/(data|domain)/').hasMatch(path))
          for (final to in imports(path))
            if (to.contains('/presentation/')) '$path uses $to',
    ], isEmpty);
  });

  test('only the data side talks to a server', () {
    const wire = {'http', 'web_socket_channel', 'sembast', 'sembast_web'};
    expect([
      for (final path in sources.keys)
        if (!RegExp(r'^(core|data|features/\w+/data)/').hasMatch(path))
          for (final package in packages(path))
            if (wire.contains(package)) '$path uses $package',
    ], isEmpty);
  });

  test('models and rules draw nothing', () {
    expect([
      for (final path in sources.keys)
        if (RegExp(r'^(features/\w+/)?domain/').hasMatch(path))
          for (final line in sources[path]!)
            if (RegExp(r"package:flutter/(material|widgets|cupertino)").hasMatch(line))
              '$path: $line',
    ], isEmpty);
  });

  test('no file grows past a thousand lines', () {
    expect([
      for (final MapEntry(key: path, value: lines) in sources.entries)
        if (lines.length > 1000 &&
            !path.startsWith('elpian/') &&
            // A list of every emoji.
            path != 'shared/widgets/emoji_catalog.dart')
          '$path: ${lines.length}',
    ], isEmpty);
  });
}
