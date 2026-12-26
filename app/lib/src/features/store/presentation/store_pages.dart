import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import 'market_screen.dart';
import '../../themes/presentation/themes_store_screen.dart';
import '../../../design/widgets/docked_panel.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/customization/props/color_props.dart';

/// Agents, apps and the person's own bots, on a page of their own.
Future<void> showMarketPage(
  BuildContext context,
  AppDependencies deps, {
  MarketTab tab = MarketTab.all,
}) => showPageOrDock(
  context,
  (_) => PlaceAccent(ColorProps.market, child: MarketScreen(dependencies: deps, tab: tab)),
);

/// Themes: the ones that ship with Decillion and the Store's, in one list.
Future<void> showThemesPage(BuildContext context, AppDependencies deps) =>
    showPageOrDock(context, (_) => PlaceAccent(ColorProps.market, child: ThemesStoreScreen(dependencies: deps)));
