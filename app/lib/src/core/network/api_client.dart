import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../cache/read_cache.dart';
import '../l10n/l10n.dart';
import 'session_store.dart';
import 'signing.dart';

/// Thrown when the gateway returns a structured error.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status = 500});

  final String code;
  final String message;
  final int status;

  bool get isUnauthenticated => code == 'UNAUTHENTICATED' || status == 401;
  bool get isPermission =>
      code == 'PERMISSION_DENIED' || code == 'PERMISSION' || status == 403;
  bool get isNotFound => code == 'NOT_FOUND' || status == 404;

  @override
  String toString() => appL10n.apiexception(status, code, message);
}

/// Typed response envelope returned by every namespace/action call.
class ApiResponse {
  const ApiResponse(this.status, this.body, {this.stale = false});

  final int status;
  final dynamic body; // decoded JSON (Map/List/String/num/bool)

  /// True when the node could not be reached and this is the last answer the offline cache kept.
  final bool stale;

  bool get ok => status >= 200 && status < 300;
}

/// The Buddy HTTP client. Every request is Ed25519-signed with the
/// account's identity key and carries the session bearer token, so each action
/// runs with the user's identity — this is what lets an app frontend call
/// its backend "as the user".
class BuddyApiClient {
  BuddyApiClient({
    required this.baseUrl,
    Session? session,
    this.timeout = const Duration(seconds: 60),
    http.Client? httpClient,
    this.cache,
  })  : _http = httpClient ?? http.Client(),
        _session = session {
    cache?.bind(session?.accountId);
  }

  final String baseUrl;

  /// The offline cache (null: none). It follows [session]: whichever account is signed in is the only one it serves.
  final ReadCache? cache;

  Session? _session;
  Session? get session => _session;
  set session(Session? value) {
    _session = value;
    cache?.bind(value != null && value.isLoggedIn ? value.accountId : null);
  }

  final Duration timeout;
  final http.Client _http;

  RequestSigner? _signer;

  /// One signer per key, so its derived key pair is kept between requests.
  RequestSigner? get signer {
    final key = session?.privateKey;
    if (key == null) return null;
    final held = _signer;
    if (held != null && held.privateKeyHex == key) return held;
    return _signer = RequestSigner(key);
  }

  bool get isAuthenticated => session != null && session!.isLoggedIn;

  /// Call an action at /v1/{namespace}/{action}.
  ///
  /// [anonymous] matches Expo `call(..., { anonymous: true })`: no bearer and
  /// no Ed25519 headers (sign-in and public auth.config).
  Future<ApiResponse> call(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? requestTimeout,
    bool anonymous = false,
  }) async {
    final path = '/v1/$namespace/$action';
    // The account this request is made for: what comes back is cached for it, never for whoever is signed in later.
    final account = isAuthenticated && !anonymous ? session!.accountId : null;
    final cached = account != null && cache != null && cache!.handles(namespace, action);
    // Always send a JSON object. The node rejects an empty body in Decode, and
    // the signature covers the exact bytes on the wire (same as the Expo client).
    final rawBody = jsonEncode(body);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (!anonymous &&
          session?.token != null &&
          session!.token.isNotEmpty)
        'Authorization': 'Bearer ${session!.token}',
    };
    final signer = this.signer;
    if (!anonymous && signer != null && signer.hasKey) {
      headers.addAll(
        await signer.signRequest(method: 'POST', path: path, body: rawBody),
      );
    }
    final uri = Uri.parse('$baseUrl$path');
    late http.Response resp;
    try {
      resp = await _http
          .post(uri, headers: headers, body: rawBody)
          .timeout(requestTimeout ?? timeout);
    } on TimeoutException {
      final kept = cached ? await cache!.recall(account, namespace, action, body, network: true) : null;
      if (kept != null) return ApiResponse(200, kept, stale: true);
      throw ApiException(
        'TIMEOUT',
        appL10n.theServerDidNotAnswerIn,
        status: 504,
      );
    } on http.ClientException catch (e) {
      final kept = cached ? await cache!.recall(account, namespace, action, body, network: true) : null;
      if (kept != null) return ApiResponse(200, kept, stale: true);
      throw ApiException('NETWORK', appL10n.networkError(e.message), status: 0);
    }
    final decodedBody = resp.body.isEmpty ? null : _tryDecode(resp.body);
    final apiResp = ApiResponse(resp.statusCode, decodedBody);
    // The node (or the proxy before it) is down: the cache answers a read it can.
    if (cached && const {502, 503, 504}.contains(apiResp.status)) {
      final kept = await cache!.recall(account, namespace, action, body, network: true);
      if (kept != null) return ApiResponse(200, kept, stale: true);
    }
    if (apiResp.status < 400 && account != null && cache != null) {
      if (cached) {
        unawaited(cache!.store(account, namespace, action, body, decodedBody));
      } else {
        unawaited(cache!.noteWrite(account, namespace, action, body));
      }
    }
    if (apiResp.status >= 400) {
      final errBody = decodedBody is Map ? decodedBody : null;
      throw ApiException(
        (errBody?['code'] as String?) ?? 'ERROR',
        (errBody?['error'] as String?) ?? resp.body,
        status: apiResp.status,
      );
    }
    return apiResp;
  }

  /// What the offline cache holds for a read, without asking the node (null: nothing, or no cache).
  /// Screens show it at once and replace it with the node's answer.
  Future<ApiResponse?> peek(String namespace, String action, {Map<String, dynamic> body = const {}}) async {
    final c = cache;
    if (c == null || !isAuthenticated || !c.handles(namespace, action)) return null;
    final kept = await c.recall(session!.accountId, namespace, action, body);
    return kept == null ? null : ApiResponse(200, kept, stale: true);
  }

  /// Health probe.
  Future<bool> ping() async {
    try {
      final resp = await _http
          .get(Uri.parse('$baseUrl/healthz'))
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static dynamic _tryDecode(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }

  void dispose() => _http.close();
}
