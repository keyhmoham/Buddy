import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/paged.dart';
import '../../../data/providers.dart';
import '../../../domain/models/bot.dart';

/// What others published, of one kind ('agent' or 'tool') and by words.
typedef MarketAsk = ({String type, String query});

final marketFeedProvider = AsyncNotifierProvider.autoDispose
    .family<MarketFeed, Paged<MarketListing>, MarketAsk>(MarketFeed.new);

class MarketFeed extends PagedNotifier<MarketListing> {
  MarketFeed(this.ask);
  final MarketAsk ask;

  static const _pageSize = 20;

  @override
  Object idOf(MarketListing item) => item.id;

  @override
  Future<({List<MarketListing> items, bool more})> read(List<MarketListing> before) async {
    final page = await ref.read(buddyServiceProvider).fetchMarket(
      type: ask.type,
      query: ask.query,
      limit: _pageSize,
      offset: before.length,
    );
    return (items: page, more: page.length >= _pageSize);
  }
}
