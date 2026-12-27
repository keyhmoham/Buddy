import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'protocol.dart';

/// The device's own network: `package:http` (the platform's HTTP stack; on the web the browser's, with
/// CORS and without `Cookie`/`Referer`) and `web_socket_channel`. The broker checks every address first.
class HttpDeviceNet implements DeviceNet {
  HttpDeviceNet({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) async {
    final req = http.Request(method, Uri.parse(url))..headers.addAll(headers);
    if (body != null) req.bodyBytes = body;
    final streamed = await _client.send(req).timeout(timeout);
    final res = await http.Response.fromStream(streamed).timeout(timeout);
    return FetchResult(res.statusCode, res.reasonPhrase ?? '', res.headers, res.bodyBytes);
  }

  @override
  DeviceSocket openSocket(String url, List<String>? protocols) =>
      _ChannelSocket(WebSocketChannel.connect(Uri.parse(url), protocols: protocols));
}

class _ChannelSocket implements DeviceSocket {
  _ChannelSocket(this._ch);
  final WebSocketChannel _ch;
  StreamSubscription<Object?>? _sub;

  @override
  void send(Object data) => _ch.sink.add(data);

  @override
  void close() {
    unawaited(_sub?.cancel());
    unawaited(_ch.sink.close(1000));
  }

  @override
  void listen({
    required void Function() onOpen,
    required void Function(Object data) onMessage,
    required void Function(int? code) onClose,
    required void Function() onError,
  }) {
    _ch.ready.then(
      (_) => onOpen(),
      onError: (Object _) {
        onError();
        onClose(1006);
      },
    );
    _sub = _ch.stream.listen(
      (d) {
        if (d is String) {
          onMessage(d);
        } else if (d is List<int>) {
          onMessage(d is Uint8List ? d : Uint8List.fromList(d));
        }
      },
      onError: (Object _) => onError(),
      onDone: () => onClose(_ch.closeCode),
    );
  }
}
