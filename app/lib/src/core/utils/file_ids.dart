
/// The stored file a content URL streams (`…/v1/files/<id>/content`), or ''.
String sharedFileIdOf(String url) =>
    RegExp(r'/v1/files/([0-9a-fA-F]{32})/content').firstMatch(url)?.group(1) ??
    '';
