/// Where the node of this app is. The session of the person is sent there and
/// nowhere else: a post, a message or a theme can name any address, and one
/// that got the session could act as the person who opened it.
abstract final class NodeAddress {
  static Uri? _node;

  /// Set by the client that talks to the node.
  static void use(String baseUrl) => _node = Uri.tryParse(baseUrl);

  static bool serves(Uri uri) {
    final node = _node;
    return node != null &&
        node.hasAuthority &&
        uri.scheme == node.scheme &&
        uri.host == node.host &&
        uri.port == node.port;
  }

  /// [headers] when the node answers at [uri], none for anyone else.
  static Map<String, String> headersFor(
    Uri uri,
    Map<String, String> headers,
  ) => serves(uri) ? headers : const {};
}
