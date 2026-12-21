import 'dart:async';

import 'package:http/http.dart' as http;

/// How many chat pictures are asked of the node at once from a browser. A chat opens dozens of pictures together and a
/// browser keeps only a few connections to one host (the live feed holds one of them), so the rest wait their turn instead
/// of all timing out together.
const _parallel = 4;

int _running = 0;
final List<Completer<void>> _waiting = [];

Future<T> _turn<T>(Future<T> Function() job) async {
  if (_running >= _parallel) {
    final c = Completer<void>();
    _waiting.add(c);
    await c.future;
  } else {
    _running++;
  }
  try {
    return await job();
  } finally {
    if (_waiting.isEmpty) {
      _running--;
    } else {
      _waiting.removeAt(0).complete(); // hands the turn on
    }
  }
}

bool _transient(int status) => status == 429 || status == 408 || status >= 500;

/// Reads [url] fully, trying again (a node that is busy or a network that hiccuped fails a request at random) up to
/// [attempts] times with a short growing pause. A permanent answer (404, 401, 403…) is returned at once; the caller
/// decides what it means. With [limit] set, at most a few such reads run at once.
Future<http.Response> getWithRetry(
  String url, {
  http.Client? client,
  int attempts = 3,
  Duration pause = const Duration(milliseconds: 400),
  bool limit = false,
}) {
  Future<http.Response> once() async {
    Object? last;
    for (var i = 0; i < attempts; i++) {
      if (i > 0) await Future<void>.delayed(pause * (i == 1 ? 1 : 3));
      try {
        final r = await (client != null ? client.get(Uri.parse(url)) : http.get(Uri.parse(url)));
        final retry = _transient(r.statusCode) || (r.statusCode == 200 && r.bodyBytes.isEmpty);
        if (!retry || i == attempts - 1) return r;
      } catch (e) {
        last = e;
        if (i == attempts - 1) rethrow;
      }
    }
    throw last ?? StateError('no attempt');
  }

  return limit ? _turn(once) : once();
}
