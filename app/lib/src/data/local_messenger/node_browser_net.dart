import 'dart:convert';
import 'dart:typed_data';

import 'protocol.dart';

/// `DeviceNet` for a plugin whose requests the node's kept browser makes (`browser_fetch`). The plugin writes an ordinary request with a
/// `Cookie: <name>=<value>` header; the value is the session, which goes to the node (on every call, so the node's browser always has the
/// current one) and the cookie header goes no further. The node answers with the whole body as text, so a streamed answer arrives complete.
/// Only `fetch`: sockets still go from the device.
class NodeBrowserNet implements DeviceNet {
  NodeBrowserNet(this._direct, this._via, this._call);
  final DeviceNet _direct;
  final PluginVia _via;
  final Future<({int status, String body, String contentType})> Function(
    String site,
    String method,
    String path, {
    Map<String, String> headers,
    String? body,
    String? accept,
    String? session,
  })
  _call;

  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) async {
    final u = Uri.parse(url);
    if (u.scheme != 'https' || u.host != _via.site) throw StateError('this plugin may only reach ${_via.site}');
    final keep = <String, String>{};
    String? session, accept;
    headers.forEach((k, v) {
      final key = k.toLowerCase();
      if (key == 'cookie') {
        session = RegExp('(?:^|;\\s*)${RegExp.escape(_via.cookie)}=([^;]+)').firstMatch(v)?.group(1);
      } else if (key == 'accept') {
        accept = v;
      } else if (key == 'content-type' || key == 'x-requested-with') {
        keep[key] = v;
      }
    });
    final path = u.hasQuery ? '${u.path}?${u.query}' : u.path;
    final r = await _call(
      _via.site,
      method,
      path,
      headers: keep,
      body: body == null ? null : utf8.decode(body),
      accept: accept,
      session: session,
    ).timeout(timeout);
    return FetchResult(r.status, '', {'content-type': r.contentType}, Uint8List.fromList(utf8.encode(r.body)));
  }

  @override
  DeviceSocket openSocket(String url, List<String>? protocols) => _direct.openSocket(url, protocols);
}
