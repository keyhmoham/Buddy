import 'dart:typed_data';

import 'protocol.dart';

/// `DeviceNet` for the web build, for plugins whose manifest says `web: "relay"`: a page cannot send `Cookie` or
/// `Referer`, so the request goes to the node (`relay_fetch`), which makes it with the headers the plugin wrote and
/// returns the answer. The node sees the request and answer; it stores none of it. Only `fetch`: sockets still go
/// from the page.
class RelayDeviceNet implements DeviceNet {
  RelayDeviceNet(this._direct, this._relay);
  final DeviceNet _direct;
  final Future<({int status, Map<String, String> headers, Uint8List body})> Function(
    String url,
    String method,
    Map<String, String> headers,
    Uint8List? body,
  )
  _relay;

  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) async {
    final r = await _relay(url, method, headers, body).timeout(timeout);
    return FetchResult(r.status, '', r.headers, r.body);
  }

  @override
  DeviceSocket openSocket(String url, List<String>? protocols) => _direct.openSocket(url, protocols);
}
