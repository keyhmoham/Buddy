/// Why a chat picture did not load: the node's status (0: no answer at all) and a short reason, to be shown instead of a bare
/// broken-image icon so a failure can be reported.
class ImageLoadError implements Exception {
  const ImageLoadError(this.url, this.status, this.reason);

  final String url;
  final int status;
  final String reason;

  /// Short text for a placeholder: no address, no token.
  String get brief => status > 0 && !reason.startsWith('HTTP') ? '$status · $reason' : reason;

  @override
  String toString() => 'ImageLoadError($reason)';
}

/// A short reason for a placeholder from whatever a picture failed with; never an address or a session token.
String imageFailure(Object e) {
  if (e is ImageLoadError) return e.brief;
  var t = '$e'
      .replaceAll(RegExp(r'https?://\S+'), '')
      .replaceAll(RegExp(r'token=\S+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  t = t.replaceAll(RegExp(r',?\s*uri\s*=\s*$'), '').trim();
  return t.length > 60 ? '${t.substring(0, 60)}…' : t;
}
