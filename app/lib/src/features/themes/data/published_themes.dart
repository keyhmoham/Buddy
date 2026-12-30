import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/bot.dart';

/// The themes people published.
final publishedThemesProvider = FutureProvider.autoDispose<List<MarketListing>>(
  (ref) => ref.watch(tootiServiceProvider).fetchMarket(type: 'theme', limit: 50),
);
