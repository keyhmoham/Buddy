import 'dart:async';
import 'dart:convert';

import 'protocol.dart';

/// Biggest single RPC message either side accepts (an 8 MB file as base64 is ~11 MB). Larger is dropped.
const maxRpcBytes = 16 * 1024 * 1024;

class RpcError implements Exception {
  RpcError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One end of the pipe. [handle] answers the other end's requests; [onEvent] receives its events.
/// Requests time out, and every pending one fails when the pipe is closed, so nothing waits forever
/// on a sandbox that died.
class RpcPeer {
  RpcPeer(this._transport, this._handle, this._onEvent) {
    _transport.onMessage((raw) => unawaited(_receive(raw)));
  }

  final Transport _transport;
  final Future<Object?> Function(String method, Object? params) _handle;
  final void Function(String name, Object? data) _onEvent;
  var _next = 1;
  final _pending = <int, ({Completer<Object?> done, Timer timer})>{};
  var _closed = false;

  Future<T> request<T>(String method, [Object? params, Duration timeout = const Duration(seconds: 60)]) {
    if (_closed) return Future.error(RpcError('closed'));
    final id = _next++;
    final c = Completer<Object?>();
    final timer = Timer(timeout, () {
      if (_pending.remove(id) != null) c.completeError(RpcError('$method timed out'));
    });
    _pending[id] = (done: c, timer: timer);
    _send({'k': 'req', 'id': id, 'm': method, 'p': params});
    return c.future.then((v) => v as T);
  }

  void emit(String name, [Object? data]) {
    if (!_closed) _send({'k': 'ev', 'n': name, 'd': data});
  }

  void close() {
    if (_closed) return;
    _closed = true;
    for (final p in _pending.values) {
      p.timer.cancel();
      if (!p.done.isCompleted) p.done.completeError(RpcError('closed'));
    }
    _pending.clear();
    _transport.close();
  }

  void _send(Map<String, Object?> m) => _transport.post(jsonEncode(m));

  Future<void> _receive(String raw) async {
    if (_closed || raw.length > maxRpcBytes) return;
    Object? m;
    try {
      m = jsonDecode(raw);
    } catch (_) {
      return;
    }
    if (m is! Map) return;
    switch (m['k']) {
      case 'res':
        final id = m['id'];
        final p = id is int ? _pending.remove(id) : null;
        if (p == null) return;
        p.timer.cancel();
        if (m['ok'] == true) {
          p.done.complete(m['v']);
        } else {
          p.done.completeError(RpcError('${m['e'] ?? 'failed'}'));
        }
      case 'ev':
        if (m['n'] is String) _onEvent(m['n'] as String, m['d']);
      case 'req':
        final id = m['id'];
        if (m['m'] is! String || id is! int) return;
        try {
          final v = await _handle(m['m'] as String, m['p']);
          if (!_closed) _send({'k': 'res', 'id': id, 'ok': true, 'v': v});
        } catch (err) {
          if (!_closed) _send({'k': 'res', 'id': id, 'ok': false, 'e': err is StateError ? err.message : '$err'});
        }
    }
  }
}
