import 'dart:async';
import 'dart:convert';

import '../../../../core/network/program_requests.dart';
import '../../../../elpian/elpian.dart';
import '../../../../shared/elpian/host_values.dart';

/// The host an Elpian app runs against: an App UI whose frontend is an
/// Elpian program (deploy/sandbox-computer/appui/elpian), served from the
/// space's sandbox through its preview gateway ([page], `/v1/proxy/<id>/`).
///
/// The program's SDK (`decillion-elpian.js`) speaks this protocol:
///
///   * `decillion.env` → `{display, theme: {mode, accent, colors}, user, space,
///     room, title, appUrl}` (`appUrl`: the app's own address as this client
///     reaches it)
///   * `decillion.request` `{id, target, op | path, method, query, body,
///     headers, timeoutMs}` → `{accepted}` at once; the answer comes later
///     through [settle] (the program's `__decillionSettle`) as `{id, ok, status,
///     data, error}`:
///       - target `decillion`: the space's page API, `<page>_decillion/api/<op>`
///         (agents, apps), as the person using the app;
///       - target `app`: the app's own server, `<page><path>`, which sees
///         that person too (the gateway adds their token).
///   * `decillion.compact` summary / `decillion.expand`: the phone widget.
///
/// Requests are asynchronous because a QuickJS host call cannot wait: the
/// program keeps drawing while an agent works.
class ElpianAppHost {
  ElpianAppHost({
    required this.baseUrl,
    required this.page,
    required this.headers,
    required this.settle,
    required this.env,
    ProgramRequests? requests,
    this.onCompact,
    this.onExpand,
    this.onAsleep,
  }) : _requests = requests ?? ProgramRequests();

  /// The node, e.g. `https://node.example`.
  final String baseUrl;

  /// The app's preview gateway path, `/v1/proxy/<id>/`.
  final String page;

  /// The signed-in person's credentials for the node.
  final Map<String, String> Function() headers;

  /// Hands an answer back to the program.
  final Future<void> Function(Map<String, dynamic> result) settle;

  /// How the app is shown and themed now.
  final Map<String, dynamic> Function() env;

  final void Function(Map<String, dynamic> summary)? onCompact;
  final void Function()? onExpand;

  /// Called when the app answered 503 (its computer is asleep or waking, as
  /// a platform's frontend says): wakes it and reports whether it is up, and
  /// the request is sent once more. Null: the 503 reaches the program.
  final Future<bool> Function()? onAsleep;

  final ProgramRequests _requests;
  bool _disposed = false;

  /// The page API ops a program may call.
  static const ops = {
    'context',
    'tools',
    'microtools',
    'call',
    'agents',
    'ask',
    'frontend',
    'show',
  };

  Map<String, HostCallHandler> handlers() => {
        'decillion.env': (_, __) => HostValues.reply('object', {...env(), 'appUrl': appUrl}),
        'decillion.request': _request,
        'decillion.compact': _compact,
        'decillion.expand': (_, __) {
          onExpand?.call();
          return HostValues.reply('bool', onExpand != null);
        },
      };

  /// Stops answering: the program is gone.
  void dispose() {
    _disposed = true;
    _requests.close();
  }

  FutureOr<String> _request(String apiName, String payload) {
    final req = decodeRequest(payload);
    final id = '${req?['id'] ?? ''}';
    if (req == null || id.isEmpty) {
      return HostValues.reply('object', {'error': 'decillion.request needs {id, target, op or path}'});
    }
    final Uri url;
    try {
      url = urlFor(req);
    } on FormatException catch (e) {
      return HostValues.reply('object', {'error': e.message, 'status': 400});
    }
    unawaited(perform(req, url).then((result) async {
      if (_disposed) return;
      await settle({'id': id, ...result});
    }));
    return HostValues.reply('object', {'accepted': true});
  }

  FutureOr<String> _compact(String apiName, String payload) {
    final summary = decodeRequest(payload);
    if (summary == null) {
      return HostValues.error('invalid_argument', 'decillion.compact takes a summary object');
    }
    onCompact?.call(summary);
    return HostValues.reply('bool', true);
  }

  /// A request object from a host call's payload (JSON, possibly encoded
  /// twice by the bridge).
  static Map<String, dynamic>? decodeRequest(String payload) {
    dynamic v = HostValues.decode(payload);
    if (v is String) v = HostValues.decode(v);
    if (v is List && v.isNotEmpty) v = v.first;
    return v is Map ? v.cast<String, dynamic>() : null;
  }

  /// The app's own address as this client reaches it, absolute (ends with
  /// `/`): what the program builds addresses of its own files from, e.g. for
  /// a Scene3D's models and game packs, which the engine downloads itself.
  String get appUrl {
    final root = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$page';
    final abs = Uri.base.resolve(root).toString();
    return abs.endsWith('/') ? abs : '$abs/';
  }

  /// Where a request goes. Only the app's own preview: never another site,
  /// never another app.
  Uri urlFor(Map<String, dynamic> req) {
    final root = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$page';
    String rest;
    switch ('${req['target'] ?? ''}') {
      case 'decillion':
        final op = '${req['op'] ?? ''}';
        if (!ops.contains(op)) {
          throw FormatException('unknown Decillion op "$op"');
        }
        rest = '_decillion/api/$op';
      case 'app':
        rest = '${req['path'] ?? ''}'.replaceFirst(RegExp(r'^/+'), '');
        final segments = rest.split('?').first.split('/');
        if (rest.contains('://') ||
            rest.contains('\\') ||
            segments.any((s) => s == '..' || s == '.') ||
            rest.startsWith('_decillion/')) {
          throw FormatException('"$rest" is not a path of this app');
        }
      default:
        throw const FormatException('target is "decillion" or "app"');
    }
    final url = Uri.parse(root + rest);
    final query = req['query'];
    if (query is Map && query.isNotEmpty) {
      return url.replace(queryParameters: {
        ...url.queryParameters,
        for (final e in query.entries)
          if (e.value != null)
            '${e.key}': e.value is String ? e.value as String : jsonEncode(e.value),
      });
    }
    return url;
  }

  /// Runs a request and describes the outcome for the program.
  Future<Map<String, dynamic>> perform(Map<String, dynamic> req, Uri url) async {
    final ms = (req['timeoutMs'] as num?)?.toInt() ?? 120000;
    try {
      final res = await _send(
        req,
        url,
        Duration(milliseconds: ms.clamp(1000, 600000).toInt()),
      );
      if (req['target'] == 'app') {
        // The app's server answered: the program decides what a status means.
        return {'ok': true, 'status': res.status, 'data': res.toData()};
      }
      if (res.ok) return {'ok': true, 'status': res.status, 'data': res.json};
      final message = switch (res.json) {
        final Map<dynamic, dynamic> m =>
          '${m['error'] ?? m['message'] ?? 'request failed'}',
        _ => 'request failed (HTTP ${res.status})',
      };
      return {'ok': false, 'status': res.status, 'error': message};
    } on TimeoutException {
      return {'ok': false, 'status': 504, 'error': 'timed out'};
    } catch (e) {
      return {'ok': false, 'status': 0, 'error': '$e'};
    }
  }

  /// The source of the app's program, [entry] under its page.
  Future<String> readProgram(String entry) async {
    final path = entry.replaceFirst(RegExp(r'^/+'), '');
    final root = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$page';
    final res = await _send(
      const {},
      Uri.parse('$root${root.endsWith('/') ? '' : '/'}$path'),
      const Duration(minutes: 2),
    );
    if (res.status != 200) {
      throw StateError(
        'The app did not serve its program ($path): HTTP ${res.status}',
      );
    }
    return res.text;
  }

  /// Sends it as the signed-in person, once more after waking an app that
  /// sleeps.
  Future<ProgramAnswer> _send(
    Map<String, dynamic> req,
    Uri url,
    Duration timeout,
  ) async {
    Future<ProgramAnswer> send() => _requests.send(
      req,
      url,
      own: {
        ...headers(),
        if (req.containsKey('body')) 'Content-Type': 'application/json',
      },
      timeout: timeout,
    );
    final res = await send();
    final wake = onAsleep;
    final again =
        res.status == 503 && wake != null && !_disposed && await wake();
    return again ? send() : res;
  }
}
