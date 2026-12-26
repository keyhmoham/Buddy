import '../../core/l10n/l10n.dart';

/// Thrown for an error answer of the node's messenger actions (or of the payments gateway). [source] is `bridge` when the
/// network's own bridge said it: its [code] then tells a person why (a wrong
/// phone number, a bad code).
class GatewayException implements Exception {
  const GatewayException(this.code, this.message, {this.status = 0, this.source = ''});
  final String code;
  final String message;
  final int status;
  final String source;

  bool get isExpiredSession => code == 'session_expired' || code == 'unauthenticated';
  bool get isUnavailable => status == 0 || status == 404 || status >= 502;

  @override
  String toString() => appL10n.gatewayexception(status, code, message);
}
