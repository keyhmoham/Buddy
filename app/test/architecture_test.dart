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
    'music',
    'explore',
    'developer',
    'settings',
    'chats',
    'feed',
  ];

  final sources = {
    for (final f in Directory('lib/src').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart')) f.path.substring('lib/src/'.length): f.readAsLinesSync(),
  };
  final import = RegExp(r"""^(?:(?:import|export|part) |if \(dart\.[^)]*\) )'([^']+)'""");

  /// The files of the app that [path] imports, seen from `lib/src`.
  Iterable<String> imports(String path) sync* {
    for (final line in sources[path]!) {
      final to = import.firstMatch(line.trimLeft())?[1];
      if (to == null || to.startsWith('dart:')) continue;
      if (to.startsWith('package:tooti/src/')) {
        yield to.substring('package:tooti/src/'.length);
      } else if (!to.startsWith('package:')) {
        yield Uri.parse(path).resolve(to).path;
      }
    }
  }

  Iterable<String> packages(String path) => [
    for (final line in sources[path]!) ?RegExp(r"^import 'package:(\w+)/").firstMatch(line)?[1],
  ];

  test('every file is in a layer', () {
    expect(sources.length, greaterThan(800));
    expect({for (final p in sources.keys) p.split('/').first}, {...layers.keys});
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
                  features.indexOf(to.split('/')[1]) > features.indexOf(path.split('/')[1]))
                '$path uses $to',
      ],
      isEmpty,
      reason: 'go to a page of a later feature through AppRoutes',
    );
  });

  test('no file needs one that needs it', () {
    final done = <String>{}, open = <String>[];
    final circles = <String>[];
    void visit(String path) {
      if (done.contains(path) || !sources.containsKey(path)) return;
      final at = open.indexOf(path);
      if (at >= 0) return circles.add([...open.skip(at), path].join(' > '));
      open.add(path);
      // The parts of a library are one file in several.
      final parts = {
        for (final line in sources[path]!)
          if (RegExp(r"^part '([^']+)'").firstMatch(line)?[1] case final to?) Uri.parse(path).resolve(to).path,
      };
      for (final to in imports(path)) {
        if (!parts.contains(to)) visit(to);
      }
      open.removeLast();
      done.add(path);
    }

    sources.keys.forEach(visit);
    expect(circles, isEmpty);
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
            if (RegExp(r'package:flutter/(material|widgets|cupertino)').hasMatch(line)) '$path: $line',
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

  /// The files in which [what] stands, without the engine and what was generated.
  Set<String> filesWith(RegExp what) => {
    for (final MapEntry(key: path, value: lines) in sources.entries)
      if (!path.startsWith('elpian/') && !path.endsWith('.freezed.dart') && lines.any(what.hasMatch)) path,
  };

  // Those that are left from before the providers. Move one when you change
  // its page, and lower the number.
  test('pages do not take up calling services themselves', () {
    final call = RegExp(
      r'await [^;{}]*?(\(tootiServiceProvider\)|\b\w*([sS]ervice|[aA]pi|[rR]epo|[rR]epository|[mM]essengers))[!?]?\s*\.\w+\(',
    );
    var left = 0;
    for (final MapEntry(key: path, value: lines) in sources.entries) {
      if (path.contains('/presentation/') && !RegExp(r'(model|controller)\.dart$').hasMatch(path)) {
        left += call.allMatches(lines.join('\n')).length;
      }
    }
    expect(left, lessThanOrEqualTo(222), reason: 'put the call in the provider of the page');
  });

  test('nothing asks the node on a clock', () {
    expect(filesWith(RegExp(r'Timer\.periodic\(')), {
      // The one line to the node: is it still alive?
      'core/live/live_connection.dart',
      // Says that this person is still in the call, or still at the computer.
      'features/calls/presentation/call.dart',
      'features/computer/presentation/keep_awake.dart',
      // A computer that starts up, for as long as its page is open.
      'features/computer/presentation/space_computer.dart',
      // The machine's own numbers and logs, which change by the second.
      'features/admin/presentation/admin_page_host.dart',
      // Another server, or a window of another site, that announces nothing.
      'features/account/presentation/bale_pay_panel.dart',
      'features/messengers/presentation/login/embedded_login_view_io.dart',
      'features/tools/presentation/connect/oauth_window_web.dart',
      // Clocks on the screen: nothing is asked.
      'features/auth/presentation/verify_code_form.dart',
      'features/voice/live/live_voice_controller.dart',
      'features/voice/voice_recorder_bar.dart',
      'shared/ui_kit/kit_carousel.dart',
      'shared/ui_kit/kit_clock.dart',
    }, reason: 'follow the topic with ref.follow; see docs/architecture.md');
  });

  test('the node is followed in one way', () {
    expect(filesWith(RegExp(r'\bLiveReader\(')), {
      'core/live/live_reader.dart',
      // `follow` and `keepRead`, which every other provider uses.
      'data/providers.dart',
      // What it follows changes while it lives: another thread, space or run.
      'features/conversation/presentation/conversation.dart',
      'features/gadgets/presentation/gadgets.dart',
      'features/workspace/presentation/workspace.dart',
      // No provider: a stream, or what a page or a window made and ends.
      'data/repositories/agent_overlay_repository.dart',
      'data/services/node_messenger_api.dart',
      'features/desk/presentation/desk_controller.dart',
      'features/developer/presentation/developer_run_sheet.dart',
      'features/voice/live/live_voice_backend.dart',
    }, reason: 'ref.follow, or ref.keepRead in a Notifier; see docs/live.md');
  });

  // A provider that is kept outlives the page, and the person.
  test('what is kept of a person goes with their account', () {
    final kept = RegExp(
      r'^final (\w+Provider) = (?:Async)?(?:Notifier|Future|Stream)?Provider(?!\w*\.autoDispose)[\s\S]*?(?=\n[^\s})\]]|$(?![\s\S]))',
      multiLine: true,
    );
    final without = <String>{};
    for (final lines in sources.values) {
      final text = lines.join('\n');
      for (final m in kept.allMatches(text)) {
        final notifier = RegExp(r'\((\w+)\.new').firstMatch(m[0]!)?[1];
        final body = notifier == null ? m[0]! : RegExp('class $notifier\\b[\\s\\S]*?\\n}').firstMatch(text)?[0] ?? '';
        if (!body.contains('accountIdProvider')) without.add(m[1]!);
      }
    }
    expect(without, {
      // The ways to the node themselves: they carry who is signed in.
      'apiClientProvider', 'tootiServiceProvider', 'sessionProvider', 'pushNotificationsProvider',
      'nodeMessengerApiProvider', 'agentApiProvider', 'toolsApiProvider', 'deskApiProvider', 'gadgetsApiProvider',
      // Made again with what they are built on.
      'messengerPluginsProvider', 'pictureProvider', 'decillionLookProvider',
      // Of the device, or the same for everyone.
      'callMediaProvider', 'hostAgentProvider', 'clipMutedProvider', 'openOverlaysProvider',
      'browserHistoryProvider',
      // Follows the session by itself: someone who signs out is led to the sign-in page.
      'routerProvider',
    }, reason: 'ref.watch(accountIdProvider), or autoDispose');
  });

  test('nothing of a person is kept outside the providers', () {
    expect(
      filesWith(RegExp(r'^(  static final|final) [^=]*\b\w+ = (<.*>)?(\{\}|\[\]);')),
      {
        // Sizes, places and downloads: no words of anyone.
        'core/cache/blob_cache_io.dart',
        'core/network/cached_image_io.dart',
        'core/network/fetch_retry.dart',
        'design/theme/halo_ring_cache.dart',
        'features/conversation/presentation/room_chat_scroll.dart',
        'features/conversation/presentation/widgets/attachment_bubble.dart',
        'features/tools/presentation/connect/mcp_sign_in.dart',
        // The drawn lines of the parrots, the same for everyone.
        'shared/pet/parrot_painter.dart',
        // The look before a theme was tried.
        'shared/agui/theme_card.dart',
      },
      reason: 'a Provider that watches accountIdProvider',
    );
  });

  test('widgets read providers with their ref', () {
    final widget = RegExp(
      r'^class \w+(?:<.*?>)? extends (?:\w*Widget|\w*State<.*?>|_\w+Base)\b[\s\S]*?^}',
      multiLine: true,
    );
    expect({
      for (final MapEntry(key: path, value: lines) in sources.entries)
        if (widget.allMatches(lines.join('\n')).any((m) => m[0]!.contains('context.read('))) path,
    }, isEmpty);
  });

  test('what is shared is in a provider', () {
    expect(
      filesWith(RegExp(r'\b(extends|with|implements) ChangeNotifier\b')),
      {
        // The look of the app, which the design layer hands down itself.
        'design/customization/theme_pack_controller.dart',
        'design/layout/pane_layout.dart',
        'design/theme/app_settings.dart',
        // The messengers: made by a provider, changed in place because a
        // person can have thousands of chats.
        'data/local_messenger/local_messenger_hub.dart',
        'data/messenger_plugins/plugin_host.dart',
        'data/repositories/agent_overlay_repository.dart',
        'data/repositories/messenger_repository/state.dart',
        // One page, or one window, makes it, owns it and ends it.
        'features/conversation/presentation/widgets/room_chat_chrome.dart',
        'features/desk/presentation/desk_controller.dart',
        'features/explore/presentation/explore_search.dart',
        'features/messengers/presentation/found/found_deeds.dart',
        'features/messengers/presentation/found/network_search.dart',
        'features/messengers/presentation/mini_app/mini_app_state.dart',
        'features/themes/presentation/studio/theme_studio_model.dart',
        'features/voice/live/live_voice_controller.dart',
        'shared/navigation/chat_parts.dart',
        'shared/profile/profile_model.dart',
      },
      reason: 'write a Notifier; see docs/architecture.md',
    );
  });

  test('nothing is handed the node: it is read where it is used', () {
    expect(
      {
        for (final path in filesWith(RegExp(r'^\s+final TootiService\?? \w+;')))
          if (path.contains('/presentation/') && !path.endsWith('_model.dart')) path,
      },
      {
        // No widgets: what a page or a plain function works with.
        'features/agents/presentation/bot_work.dart',
        'features/assistant/presentation/host_agent_io.dart',
        'features/conversation/presentation/room_chat_actions.dart',
        'features/explore/presentation/explore_search.dart',
        'features/messengers/presentation/agent_reply.dart',
        'features/tools/presentation/connect/mcp_sign_in.dart',
      },
      reason: 'ref.watch(tootiServiceProvider)',
    );
  });

  test('no mixin names a library that is loaded later', () {
    final deferred = RegExp(r'deferred as (\w+);');
    expect(
      [
        for (final MapEntry(key: path, value: lines) in sources.entries)
          for (final name in [for (final line in lines) ?deferred.firstMatch(line)?[1]])
            for (final part in [
              path,
              for (final line in lines)
                if (line.startsWith("part '")) Uri.parse(path).resolve(import.firstMatch(line)![1]!).path,
            ])
              for (final body in RegExp(
                r'^(?:base )?mixin .*?^\}',
                multiLine: true,
                dotAll: true,
              ).allMatches(sources[part]!.join('\n')))
                if (body[0]!.contains(RegExp('\\b$name\\.'))) '$part: $name',
      ],
      isEmpty,
      reason: 'the release build for phones fails on it: use a function beside the import',
    );
  });

  test('a page watches what it shows, it does not load it', () {
    expect(filesWith(RegExp(r'\bFutureBuilder\b|\bStreamBuilder\b')), {
      // A file on this device, and the choices a caller already asked for.
      'features/messengers/presentation/chat/animated_media.dart',
      'shared/widgets/reaction_picker.dart',
    }, reason: 'write a FutureProvider and watch it');
  });

  test('there is one way to tell the person something', () {
    expect(filesWith(RegExp(r'\bScaffoldMessenger\b|\bSnackBar\(')), {
      'core/utils/context_extensions.dart',
      // A panel shows its own messages, and one of them holds a button.
      'features/chats/presentation/messenger_panel.dart',
    }, reason: 'say, or context.showMessage');
  });

  test('the docs name files that exist', () {
    final files = {
      for (final dir in ['lib', 'test', 'tool'])
        for (final f in Directory(dir).listSync(recursive: true))
          if (f is File) 'app/${f.path}',
    };
    final docs = [
      for (final f in Directory('../docs').listSync())
        if (f is File && f.path.endsWith('.md')) f,
      for (final path in ['../README.md', 'README.md'])
        if (File(path).existsSync()) File(path),
    ];
    expect(docs.length, greaterThan(6));
    expect([
      for (final doc in docs)
        for (final m in RegExp(r'`([\w./-]+\.(?:dart|arb))`').allMatches(doc.readAsStringSync()))
          if (!files.any((f) => '/$f'.endsWith('/${m[1]}'))) '${doc.path}: ${m[1]}',
    ], isEmpty);
    expect([
      for (final doc in docs)
        if (doc.path.contains('/docs/'))
          for (final m in RegExp(r'\]\((?!http|#)([^)#]+)').allMatches(doc.readAsStringSync()))
            if (!File('${doc.parent.path}/${m[1]}').existsSync() &&
                !Directory('${doc.parent.path}/${m[1]}').existsSync())
              '${doc.path}: ${m[1]}',
    ], isEmpty);
  });
}
