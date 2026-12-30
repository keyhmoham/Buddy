import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_backend.dart';
import '../../core/cache/platform_backend.dart';
import '../../core/cache/read_cache.dart';
import '../../core/network/api_client.dart';
import '../../core/network/node_config.dart';
import 'tooti_service.dart';

/// The signed HTTP client. Reads are kept per account in an encrypted offline
/// cache (core/cache): chats, rooms, spaces, histories, files.
final apiClientProvider = Provider<TootiApiClient>((ref) {
  final client = TootiApiClient(
    baseUrl: resolveApiBaseUrl(),
    cache: ReadCache(LazyCacheBackend(createPlatformBackend)),
  );
  ref.onDispose(client.dispose);
  return client;
});

/// The Decillion node's actions.
final tootiServiceProvider = Provider<TootiService>((ref) => TootiService(ref.watch(apiClientProvider)));
