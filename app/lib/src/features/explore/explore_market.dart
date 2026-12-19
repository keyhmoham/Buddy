import 'package:flutter/material.dart';

import '../../app_dependencies.dart';
import '../../core/deferred/deferred_loader.dart';
import '../../core/theme/theme_pack.dart';
import '../../data/models/bot.dart';
import '../market/presentation/store_pages.dart' deferred as pages;
import '../market/presentation/market_screen.dart' deferred as market;
import '../market/presentation/themes_store_screen.dart' deferred as themes;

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

/// Opens the person's own bots.
Future<void> openMyBots(BuildContext context, AppDependencies dependencies) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await pages.showMyBotsPage(context, dependencies);
}

/// Opens the agents on the market.
Future<void> openAgents(BuildContext context, AppDependencies dependencies) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await pages.showAgentsPage(context, dependencies);
}

/// Opens the apps on the market.
Future<void> openApps(BuildContext context, AppDependencies dependencies) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await pages.showAppsPage(context, dependencies);
}

/// Opens the themes page.
Future<void> openThemes(BuildContext context, AppDependencies dependencies) async {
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

/// Switches to a theme that ships with the app.
Future<void> applyBuiltinTheme(
  BuildContext context,
  AppDependencies dependencies,
  ThemePack pack,
) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await themes.applyBuiltinThemePack(context, dependencies, pack);
}
