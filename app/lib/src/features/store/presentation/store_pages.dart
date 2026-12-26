import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../design/widgets/overlay_panels.dart' show showPageOrDock;
import 'market_screen.dart';
import '../../themes/presentation/themes_store_screen.dart';

/// Agents, apps and the person's own bots, on a page of their own.
Future<void> showMarketPage(
  BuildContext context,
  AppDependencies deps, {
  MarketTab tab = MarketTab.all,
}) => showPageOrDock(
  context,
  (_) => MarketScreen(dependencies: deps, tab: tab),
);

/// Themes: the ones that ship with Decillion and the Store's, in one list.
Future<void> showThemesPage(BuildContext context, AppDependencies deps) =>
    showPageOrDock(context, (_) => ThemesStoreScreen(dependencies: deps));
