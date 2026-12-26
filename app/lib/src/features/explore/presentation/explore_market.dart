import 'package:flutter/material.dart';

import '../../../core/utils/deferred_loader.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/app_dependencies.dart';
import '../../store/presentation/market_screen.dart' deferred as market;
import '../../store/presentation/store_pages.dart' deferred as pages;
import '../../themes/presentation/themes_store_screen.dart' deferred as themes;

/// Explore's way into the Store. The Store's screens stay out of the first
/// bundle (they are deferred, like the old You-tab card's), and load the
/// first time a shelf button needs one.
final _loader = DeferredLoader(() async {
  await Future.wait([
    pages.loadLibrary(),
    market.loadLibrary(),
    themes.loadLibrary(),
  ]);
});

/// Opens the agents and apps, on the market and the person's own.
Future<void> openMarket(
  BuildContext context,
  AppDependencies dependencies,
) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await pages.showMarketPage(context, dependencies);
}

/// Opens the themes page.
Future<void> openThemes(
  BuildContext context,
  AppDependencies dependencies,
) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await pages.showThemesPage(context, dependencies);
}

/// Adds an agent or app from the Store to a space the person picks.
Future<bool> addListing(
  BuildContext context,
  AppDependencies dependencies,
  MarketListing listing,
) async {
  await _loader.ensure();
  if (!context.mounted) return false;
  return market.addMarketListingToSpace(context, dependencies, listing);
}

/// Installs a Store theme and switches to it.
Future<void> applyListingTheme(
  BuildContext context,
  AppDependencies dependencies,
  MarketListing listing,
) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await themes.installThemeListingAndApply(context, dependencies, listing);
}
