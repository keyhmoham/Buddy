import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// The open line to the node's sign-in browser (see `remote_browser.dart` for
/// what is said on it).
typedef RemoteLink = WebSocketChannel;

RemoteLink openRemoteLink(Uri uri) => WebSocketChannel.connect(uri);

/// What [uri] answers to a plain request, in one line: the status, how the
/// answer starts and who sent it. A page in front of the node (a CDN's or a
/// firewall's) is told apart by its title and the headers it adds.
Future<String> askPlainly(Uri uri) async {
  final r = await http.get(uri);
  final title = RegExp(
    r'<title[^>]*>([^<]{0,80})',
    caseSensitive: false,
  ).firstMatch(r.body)?.group(1)?.trim();
  final body = title != null
      ? 'page "$title"'
      : (r.body.length > 120 ? r.body.substring(0, 120) : r.body)
            .replaceAll(RegExp(r'\s+'), ' ');
  final seen = [
    for (final h in const ['server', 'cf-ray', 'via', 'x-served-by'])
      if (r.headers[h] != null) '$h: ${r.headers[h]}',
  ];
  return '${r.statusCode} $body${seen.isEmpty ? '' : ' [${seen.join(', ')}]'}';
}
