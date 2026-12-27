import 'package:flutter/foundation.dart';

import '../../core/l10n/l10n.dart';

/// What a project's computer is doing, as people see it.
enum ComputerState {
  /// Never started: there is no machine yet.
  none,
  starting,
  awake,
  asleep,
  failed,

  // While someone's request runs (theirs or anyone else's).
  waking,
  sleeping,
  replacing;

  static ComputerState parse(Object? v) => switch ('$v') {
    'awake' => awake,
    'starting' => starting,
    'asleep' => asleep,
    'failed' => failed,
    'waking' => waking,
    'sleeping' => sleeping,
    'replacing' => replacing,
    _ => none,
  };

  /// On its way somewhere: the buttons wait for it.
  bool get changing =>
      this == starting ||
      this == waking ||
      this == sleeping ||
      this == replacing;

  /// Its screen is dark.
  bool get off => this == none || this == asleep || this == failed;

  String get label => switch (this) {
    none => appL10n.notStartedYet,
    starting => appL10n.starting,
    awake => appL10n.awake,
    asleep => appL10n.asleep,
    failed => appL10n.stoppedWithAnError,
    waking => appL10n.wakingUp,
    sleeping => appL10n.goingToSleep,
    replacing => appL10n.replacing,
  };
}

/// The project's computer as the node last described it.
@immutable
class ComputerInfo {
  const ComputerInfo({
    this.state = ComputerState.none,
    this.rev = '',
    this.cpu,
    this.memoryMb,
    this.diskMb,
    this.idleTimeout = Duration.zero,
  });

  factory ComputerInfo.fromJson(Map<String, dynamic> m) => ComputerInfo(
    state: ComputerState.parse(m['state']),
    rev: '${m['rev'] ?? ''}',
    cpu: _num(m['cpu']),
    memoryMb: _num(m['memory_mb']),
    diskMb: _num(m['disk_mb']),
    idleTimeout: Duration(seconds: (_num(m['idle_timeout_sec']) ?? 0).round()),
  );

  final ComputerState state;

  /// Changes whenever anything shown of the computer does.
  final String rev;
  final num? cpu;
  final num? memoryMb;
  final num? diskMb;

  /// How long it stays awake with nothing using it.
  final Duration idleTimeout;

  ComputerInfo withState(ComputerState s) => ComputerInfo(
    state: s,
    rev: rev,
    cpu: cpu,
    memoryMb: memoryMb,
    diskMb: diskMb,
    idleTimeout: idleTimeout,
  );

  static num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
}

/// How to reach the computer's desktop: its viewer page (a preview gateway
/// path) and the password the viewer connects with.
@immutable
class ComputerDesktop {
  const ComputerDesktop({required this.page, required this.password});

  /// The gateway path of the app's viewer (or noVNC's own page on a machine
  /// whose desktop program predates it).
  final String page;
  final String password;

  /// The viewer's address with what it needs in the fragment (never sent
  /// to a server): [view] for a live preview that takes no input.
  String viewer({bool view = false}) {
    // noVNC's own page reads the same fragment under its own names.
    final novnc = !page.contains('decillion-view');
    final fragment = Uri(
      queryParameters: {
        'password': password,
        if (view) 'view': '1',
        if (novnc) ...{
          'autoconnect': '1',
          'reconnect': '1',
          'resize': 'scale',
          if (view) 'view_only': '1',
        },
      },
    ).query;
    return '$page#$fragment';
  }
}

/// The proxy a preview gateway path (`/v1/proxy/<id>/…`) goes through.
String? proxyIdOf(String page) =>
    RegExp(r'^/v1/proxy/([0-9a-fA-F]{32})/').firstMatch(page)?.group(1);

/// A page of the space published from its computer: a port someone (or an
/// agent) made reachable through the node's gateway.
@immutable
class PublishedPreview {
  const PublishedPreview({
    required this.id,
    required this.title,
    required this.port,
    required this.page,
    this.kind = 'preview',
  });

  factory PublishedPreview.fromJson(Map<String, dynamic> m) {
    final port = m['port'] is num
        ? (m['port'] as num).toInt()
        : int.tryParse('${m['port']}') ?? 0;
    final title = '${m['title'] ?? ''}';
    return PublishedPreview(
      id: '${m['id'] ?? ''}',
      title: title.isEmpty ? appL10n.port(port) : title,
      port: port,
      page: '${m['url'] ?? ''}',
      // Nodes before `kind` named the desktop's and apps' proxies only.
      kind:
          '${m['kind'] ?? (port == 6080 && title == 'Desktop'
                  ? 'desktop'
                  : title.startsWith('Tool · ')
                  ? 'tool'
                  : 'preview')}',
    );
  }

  final String id;
  final String title;
  final int port;

  /// The gateway path: `/v1/proxy/<id>/`.
  final String page;

  /// preview, desktop (the Computer tab's) or tool (an installed app's).
  final String kind;
}
