import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import '../cache/read_cache.dart';
import '../l10n/l10n.dart';
import 'node_address.dart';
import 'session_store.dart';
import 'signing.dart';

/// Thrown when the gateway returns a structured error.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status = 500});

  final String code;
  final String message;
  final int status;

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
  }) : _http = httpClient ?? http.Client(),
       _session = session {
    NodeAddress.use(baseUrl);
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

  /// Told of every request the node did not answer: the network, or the proxy
  /// in front of it, failed. A read answered from the [cache] instead is one.
  void Function()? onUnreached;

  /// How many times a cached read is asked in all when the edge fails it, and the pause that grows between them.
  static const readAttempts = 3;
  static const readRetryPause = Duration(milliseconds: 350);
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
    final uri = Uri.parse('$baseUrl$path');
    // A read the node can answer again is tried again when the connection fails or the proxy in front of the node
    // answers for it (a restart, a busy moment): the node itself always answers in JSON, so an HTML or empty error page
    // is the edge talking and the same call a moment later usually succeeds.
    final attempts = cached ? readAttempts : 1;
    late http.Response resp;
    for (var attempt = 1; ; attempt++) {
      try {
        resp = await _http
            .post(
              uri,
              headers: await _headers(path, rawBody, anonymous: anonymous),
              body: rawBody,
            )
            .timeout(requestTimeout ?? timeout);
      } on TimeoutException {
        onUnreached?.call();
        final kept = cached ? await cache!.recall(account, namespace, action, body, network: true) : null;
        if (kept != null) return ApiResponse(200, kept, stale: true);
        throw ApiException('TIMEOUT', appL10n.theServerDidNotAnswerIn, status: 504);
      } on http.ClientException catch (e) {
        // One more try for a dropped connection (a restart resets it); a device that is really offline is not made to wait.
        if (attempt < attempts && attempt < 2) {
          await Future<void>.delayed(readRetryPause);
          continue;
        }
        onUnreached?.call();
        final kept = cached ? await cache!.recall(account, namespace, action, body, network: true) : null;
        if (kept != null) return ApiResponse(200, kept, stale: true);
        throw ApiException('NETWORK', appL10n.networkError(e.message), status: 0);
      }
      if (attempt < attempts && isEdgeFailure(resp.statusCode, resp.body)) {
        await Future<void>.delayed(readRetryPause * attempt);
        continue;
      }
      break;
    }
    final decodedBody = resp.body.isEmpty ? null : _tryDecode(resp.body);
    final apiResp = ApiResponse(resp.statusCode, decodedBody);
    if (decodedBody is! Map && isEdgeFailure(resp.statusCode, resp.body)) onUnreached?.call();
    // The node (or the proxy before it) is down: the cache answers a read it can.
    if (cached && isEdgeFailure(apiResp.status, resp.body)) {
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
      // Only the node's own words are shown. Anything else (a proxy's HTML page, an empty body) is not for a person.
      throw ApiException(
        (errBody?['code'] as String?) ?? 'ERROR',
        (errBody?['error'] as String?) ??
            (errBody == null && _looksLikeDocument(resp.body) ? appL10n.checkYourConnectionAndTryAgain : resp.body),
        status: apiResp.status,
      );
    }
    return apiResp;
  }

  /// The headers of one POST. Every try is signed afresh: the node rejects a nonce it has seen (replay protection).
  Future<Map<String, String>> _headers(String path, String rawBody, {bool anonymous = false}) async {
    final signer = anonymous ? null : this.signer;
    final token = anonymous ? '' : session?.token ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (signer != null && signer.hasKey) ...await signer.signRequest(method: 'POST', path: path, body: rawBody),
    };
  }

  /// Sends a signed POST and hands over its answer as it arrives, for as long as the node keeps writing. It is not
  /// cached and not tried again; completing [abort] ends it.
  Future<http.StreamedResponse> open(String path, Map<String, dynamic> body, {required Future<void> abort}) async {
    final raw = jsonEncode(body);
    final request = http.AbortableRequest('POST', Uri.parse('$baseUrl$path'), abortTrigger: abort)
      ..headers.addAll(await _headers(path, raw))
      ..body = raw;
    return _http.send(request);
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
      final resp = await _http.get(Uri.parse('$baseUrl/healthz')).timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static bool _looksLikeDocument(String raw) {
    final t = raw.trimLeft();
    return t.startsWith('<') || t.isEmpty;
  }

  /// A failure made in front of the node (its proxy): 502/503/504, or a 5xx that is not the node's JSON error.
  @visibleForTesting
  static bool isEdgeFailure(int status, String body) {
    if (const {502, 503, 504}.contains(status)) return true;
    if (status < 500) return false;
    return _tryDecode(body) is! Map;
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
