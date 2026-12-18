import 'package:flutter/material.dart';

import '../../app_dependencies.dart';
import '../../core/deferred/deferred_loader.dart';
import '../../core/theme/theme_pack.dart';
import '../../data/models/bot.dart';
import '../market/presentation/bots_store_screen.dart' deferred as store;
import '../market/presentation/market_screen.dart' deferred as market;
import '../market/presentation/theme_studio_screen.dart' deferred as studio;
import '../market/presentation/themes_store_screen.dart' deferred as themes;

/// Explore's way into the Store. The Store's screens stay out of the first
/// bundle (they are deferred, like the old You-tab card's), and load the
/// first time a shelf button needs one.
final _loader = DeferredLoader(() async {
  await Future.wait([
    store.loadLibrary(),
    market.loadLibrary(),
    studio.loadLibrary(),
    themes.loadLibrary(),
  ]);
});

/// Opens the full Store (Library, Discover, Themes).
Future<void> openStore(BuildContext context, AppDependencies dependencies) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await store.showBotsStore(context, dependencies);
}

/// Opens the theme studio.
Future<void> openThemeStudio(
  BuildContext context,
  AppDependencies dependencies,
) async {
  await _loader.ensure();
  if (!context.mounted) return;
  await studio.showThemeStudio(context, dependencies);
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
