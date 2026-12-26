import 'dart:convert';

import 'package:http/http.dart' as http;

/// Sends what a program asks for: an app of the Store, or a part of a theme.
class ProgramRequests {
  ProgramRequests([http.Client? client]) : _client = client ?? http.Client();
  final http.Client _client;

  /// Sends [request] (`method`, `body`, `headers`) to [url]. [own] are the
  /// headers of the app, which a program never overrides.
  Future<ProgramAnswer> send(
    Map<String, dynamic> request,
    Uri url, {
    Map<String, String> own = const {},
    required Duration timeout,
  }) async {
    final method = '${request['method'] ?? 'GET'}'.toUpperCase();
    final sent = http.Request(method, url);
    if (request['headers'] case final Map<dynamic, dynamic> theirs) {
      for (final e in theirs.entries) {
        if (!_reserved('${e.key}')) sent.headers['${e.key}'] = '${e.value}';
      }
    }
    sent.headers.addAll(own);
    if (request.containsKey('body') && method != 'GET') {
      final body = request['body'];
      sent.headers.putIfAbsent('Content-Type', () => 'application/json');
      sent.body = body is String ? body : jsonEncode(body);
    }
    final streamed = await _client.send(sent).timeout(timeout);
    return ProgramAnswer(
      await http.Response.fromStream(streamed).timeout(timeout),
    );
  }

  void close() => _client.close();

  static bool _reserved(String name) {
    final n = name.toLowerCase();
    return n == 'authorization' ||
        n == 'cookie' ||
        n.startsWith('x-decillion-');
  }
}

class ProgramAnswer {
  ProgramAnswer(http.Response answer)
    : status = answer.statusCode,
      contentType = answer.headers['content-type'] ?? '',
      text = utf8.decode(answer.bodyBytes, allowMalformed: true);

  final int status;
  final String contentType;
  final String text;

  bool get ok => status >= 200 && status < 300;

  /// What [text] says as JSON; null when it is something else.
  late final Object? json = _json(text);

  /// How a program reads it. A very long text is cut.
  Map<String, dynamic> toData() => {
    'status': status,
    'ok': ok,
    'json': json,
    'text': text.length > 1 << 20 ? text.substring(0, 1 << 20) : text,
    'contentType': contentType,
  };

  static Object? _json(String text) {
    if (text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }
}
