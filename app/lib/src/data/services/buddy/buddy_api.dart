import 'dart:async';
import '../../../core/network/api_client.dart';
import '../../../core/network/session_store.dart';
import '../backend_capabilities.dart';

/// The way to the node every area of the service is built on: one signed
/// gateway, so every action runs with the signed-in person's identity.
abstract class BuddyApi {
  BuddyApi(this.client);

  final BuddyApiClient client;

  Session? get session => client.session;

  /// Invoke any action in the client contract. Feature-specific methods below
  /// provide convenient typed mappings; this entry point keeps administration
  /// and newly deployed additive actions available without a client release.
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    if (!BackendCapabilities.contains(namespace, action)) {
      throw ArgumentError.value('$namespace.$action', 'action',
          'Action is not part of the Buddy client contract');
    }
    final response = await client.call(
      namespace,
      action,
      body: body,
      requestTimeout: timeout,
      anonymous: anonymous,
    );
    return response.body;
  }

  Future<Map<String, dynamic>> actionMap(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    final value = await invokeAction(
      namespace,
      action,
      body: body,
      timeout: timeout,
      anonymous: anonymous,
    );
    return value is Map ? value.cast<String, dynamic>() : <String, dynamic>{};
  }

  /// A read: from the node, or (inside [fromCache]) from the offline cache alone.
  Future<ApiResponse> readBody(String namespace, String action,
      {Map<String, dynamic> body = const {}}) async {
    if (Zone.current[_cacheOnlyKey] != true) {
      return client.call(namespace, action, body: body);
    }
    final kept = await client.peek(namespace, action, body: body);
    if (kept == null) {
      throw const ApiException('CACHE_MISS', 'nothing cached', status: 404);
    }
    return kept;
  }

  static const _cacheOnlyKey = #buddyCacheOnly;

  /// Runs [read] (any of the `fetch…` reads that go through `readBody`) against the offline cache alone: it
  /// completes with what the last visit kept, or throws an [ApiException] `CACHE_MISS` when nothing is kept,
  /// and never touches the network. Screens call it first so a list or a conversation shows at once, then
  /// make the live read that replaces it.
  Future<T> fromCache<T>(Future<T> Function() read) =>
      runZoned(read, zoneValues: {_cacheOnlyKey: true});
}
