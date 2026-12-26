import 'dart:convert';

import 'package:http/http.dart' as http;

/// The text at [uri]: a program, a page or the words of a video.
Future<String> readText(
  Uri uri, {
  Map<String, String> headers = const {},
}) async {
  final answer = await http.get(uri, headers: headers);
  if (answer.statusCode != 200) {
    throw StateError('${uri.path}: HTTP ${answer.statusCode}');
  }
  return utf8.decode(answer.bodyBytes, allowMalformed: true);
}
