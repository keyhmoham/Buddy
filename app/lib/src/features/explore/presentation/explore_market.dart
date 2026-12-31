import 'package:flutter/material.dart';

import '../../../core/utils/deferred_loader.dart';
import '../../../domain/models/bot.dart';
import '../../store/presentation/market_screen.dart' deferred as market;
import '../../themes/presentation/themes_store_screen.dart' deferred as themes;

/// Explore's way into the Store. The Store's screens stay out of the first
/// bundle (they are deferred, like the old You-tab card's), and load the
/// first time a shelf button needs one.
final _loader = DeferredLoader(() async {
  await Future.wait([market.loadLibrary(), themes.loadLibrary()]);
});

/// Adds an agent or app from the Store to a space the person picks.
Future<bool> addListing(BuildContext context, MarketListing listing) async {
  await _loader.ensure();
  if (!context.mounted) return false;
  return market.addMarketListingToSpace(context, listing);
}

/// Installs a Store theme and switches to it.
Future<void> applyListingTheme(BuildContext context, MarketListing listing) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await themes.installThemeListingAndApply(context, listing);
}
