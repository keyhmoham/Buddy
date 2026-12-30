import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/l10n/l10n.dart';
import '../../core/network/session_store.dart';
import '../../core/network/signing.dart';
import '../../domain/models/bale_pay.dart';
import '../../domain/models/gateway_exception.dart';

/// What the app asks of the payments gateway: selling Decillion credits through a Bale bot
/// (پرداخت بازو). A fake stands in for it in tests.
abstract class BalePayApi {
  /// Whether this server takes Bale payments and what it sells. Never throws: a
  /// server without them (or an unreachable one) is [BalePayInfo.off].
  Future<BalePayInfo> balePayInfo();

  /// Starts a payment for one of the server's packs. The price is the server's, not the app's.
  Future<BaleCheckout> balePayCheckout(String packId);
  Future<BalePayment> balePayStatus(String paymentId);
}

/// Tooti's small payments gateway (`gateway/`, `/_tooti/v1`). Messengers are not here: they are the
/// Decillion node's `messenger` actions. A person proves their Decillion identity once with a signed
/// `whoami` and gets a short-lived gateway session.
class BalePayGateway implements BalePayApi {
  BalePayGateway({required this.baseUrl, required Session? Function() session, http.Client? client})
    : _session = session,
      _http = client ?? http.Client();

  static const prefix = '/_tooti/v1';

  final String baseUrl;
  final Session? Function() _session;
  final http.Client _http;

  String? _token;
  DateTime _expires = DateTime.fromMillisecondsSinceEpoch(0);
  Future<String>? _opening;

  Uri _uri(String path) => Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$prefix$path');

  /// The proof of identity: the headers of a signed `POST /v1/auth/whoami {}`.
  /// The gateway replays it once to the node, which checks the signature, the
  /// bearer token and that the nonce is fresh.
  Future<Map<String, String>> buildProof() async {
    final s = _session();
    if (s == null || !s.isLoggedIn) {
      throw GatewayException('unauthenticated', appL10n.signInFirst, status: 401);
    }
    final signed = await RequestSigner(s.privateKey).signRequest(method: 'POST', path: '/v1/auth/whoami', body: '{}');
    return {
      'authorization': 'Bearer ${s.token}',
      'nonce': signed[RequestSigner.headerNonce] ?? '',
      'timestamp': signed[RequestSigner.headerTimestamp] ?? '',
      'signature': signed[RequestSigner.headerSignature] ?? '',
    };
  }

  Future<String> _ensureToken({bool force = false}) {
    if (!force && _token != null && _expires.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return Future.value(_token!);
    }
    // One sign-in at a time: a proof is single-use, so two at once would waste one.
    return _opening ??= _signIn().whenComplete(() => _opening = null);
  }

  Future<String> _signIn() async {
    final resp = await _raw('POST', '/session', body: {'proof': await buildProof()}, auth: false);
    final j = resp as Map<String, dynamic>;
    _token = j['token'] as String?;
    _expires = DateTime.tryParse('${j['expires_at']}') ?? DateTime.now().add(const Duration(minutes: 20));
    if (_token == null || _token!.isEmpty) {
      throw GatewayException('invalid_proof', appL10n.theServerGaveNoSession, status: 502);
    }
    return _token!;
  }

  /// Forgets the session (on sign-out).
  void reset() {
    _token = null;
    _expires = DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<Object?> _raw(String method, String path, {Object? body, bool auth = true, String? token}) async {
    final req = http.Request(method, _uri(path));
    req.headers['Accept'] = 'application/json';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    if (auth) req.headers['Authorization'] = 'Bearer ${token ?? await _ensureToken()}';
    final http.Response resp;
    try {
      resp = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    } on TimeoutException {
      throw GatewayException('timeout', appL10n.theServerDidNotAnswerIn2, status: 504);
    } on http.ClientException catch (e) {
      throw GatewayException('network', appL10n.networkError(e.message));
    }
    Object? decoded;
    if (resp.body.isNotEmpty) {
      try {
        decoded = jsonDecode(resp.body);
      } catch (_) {
        decoded = null;
      }
    }
    if (resp.statusCode >= 400) {
      final e = decoded is Map ? decoded['error'] : null;
      if (e is Map) {
        throw GatewayException(
          '${e['code'] ?? 'error'}',
          '${e['message'] ?? resp.reasonPhrase ?? 'Error'}',
          status: resp.statusCode,
        );
      }
      throw GatewayException('error', resp.reasonPhrase ?? appL10n.error, status: resp.statusCode);
    }
    return decoded;
  }

  /// A call with the session; one expired session is renewed and the call repeated.
  Future<Map<String, dynamic>> _call(String method, String path, {Object? body}) async {
    Future<Object?> once(bool force) async => _raw(
      method,
      path,
      body: body,
      token: await _ensureToken(force: force),
    );
    Object? out;
    try {
      out = await once(false);
    } on GatewayException catch (e) {
      if (!e.isExpiredSession) rethrow;
      out = await once(true);
    }
    return out is Map ? out.cast<String, dynamic>() : <String, dynamic>{};
  }

  @override
  Future<BalePayInfo> balePayInfo() async {
    try {
      return BalePayInfo.fromJson(await _call('GET', '/payments/bale'));
    } on GatewayException catch (e) {
      // No gateway, no payments on this server, or not signed in: nothing to offer.
      if (e.isUnavailable || e.isExpiredSession || e.code == 'payments_disabled') return BalePayInfo.off;
      rethrow;
    }
  }

  @override
  Future<BaleCheckout> balePayCheckout(String packId) async =>
      BaleCheckout.fromJson(await _call('POST', '/payments/bale/checkout', body: {'pack_id': packId}));

  @override
  Future<BalePayment> balePayStatus(String paymentId) async =>
      BalePayment.fromJson(await _call('GET', '/payments/bale/${Uri.encodeComponent(paymentId)}'));

  void close() => _http.close();
}
