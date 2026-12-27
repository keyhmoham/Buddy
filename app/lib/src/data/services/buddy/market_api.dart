import 'dart:async';
import '../../../domain/models/bot.dart';
import '../../../domain/models/theme_pack_remote.dart';
import 'buddy_api.dart';

/// The Store, talent and published themes.
mixin MarketApi on BuddyApi {
  /// Records that the caller has read a space's conversation up to [at].
  Future<void> markSeen(String spaceId, DateTime at) async {
    await client.call('spaces', 'seen_set', body: {'space': spaceId, 'at': at.toUtc().toIso8601String()});
  }

  Future<List<MarketListing>> fetchMarket({String? type, String? query, int limit = 50, int offset = 0}) async {
    final resp = await client.call(
      'market',
      'list',
      body: {
        if (type != null && type.isNotEmpty) 'type': type,
        if (query != null && query.isNotEmpty) 'query': query,
        'limit': limit,
        if (offset > 0) 'offset': offset,
      },
    );
    final list = (resp.body as Map?)?['items'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(MarketListing.fromJson).toList();
  }

  Future<String> publishListing({
    required String botId,
    required String type,
    required String name,
    String description = '',
    int price = 0,
    String category = '',
  }) async {
    final resp = await client.call(
      'market',
      'publish',
      body: {
        'bot': botId,
        'type': type,
        'name': name,
        'description': description,
        'price': price,
        'category': category,
      },
    );
    return ((resp.body as Map?)?['listing_id'] as String?) ?? '';
  }

  Future<void> unpublishListing(String listingId) async {
    await client.call('market', 'unpublish', body: {'listing': listingId});
  }

  /// Install a listing into a workspace (`market.install` requires space).
  Future<String> installListing(String listingId, {String? spaceId}) async {
    if (spaceId == null || spaceId.isEmpty) {
      throw ArgumentError.value(spaceId, 'spaceId', 'market.install needs space');
    }
    final resp = await client.call('market', 'install', body: {'listing': listingId, 'space': spaceId});
    return ((resp.body as Map?)?['bot_id'] as String?) ?? '';
  }

  /// Apply a theme listing (`themes.apply` with listing — Expo SOT).
  Future<void> installThemeListing(String listingId) async {
    await client.call('themes', 'apply', body: {'listing': listingId});
  }

  Future<CreatedTheme> createTheme({
    required String name,
    String description = '',
    required String packJson,
    bool publish = false,
  }) async {
    final resp = await client.call(
      'themes',
      'create',
      body: {'name': name, 'description': description, 'pack': packJson, 'publish': publish},
    );
    final body = resp.body as Map? ?? {};
    return CreatedTheme(
      themeId: '${body['theme_id'] ?? ''}',
      listingId: '${body['listing_id'] ?? ''}',
      status: '${body['status'] ?? ''}',
    );
  }

  Future<ActiveThemePack?> fetchActiveTheme() async {
    final resp = await client.call('themes', 'active');
    final body = resp.body as Map? ?? {};
    if (body['active'] != true) return null;
    final raw = '${body['pack_json'] ?? ''}';
    if (raw.isEmpty) return null;
    return ActiveThemePack(
      themeId: '${body['theme_id'] ?? ''}',
      listingId: '${body['listing_id'] ?? ''}',
      packJson: raw,
    );
  }

  Future<void> uninstallActiveTheme() async {
    await client.call('themes', 'uninstall');
  }
}
