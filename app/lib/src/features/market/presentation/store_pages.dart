import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/overlay_panels.dart' show showPageOrDock;
import '../../../shared/widgets/page_app_bar.dart';
import '../../agents/presentation/agents_screen.dart';
import '../../explore/explore_text.dart';
import 'market_screen.dart';
import 'themes_store_screen.dart';

/// The pages Explore's shelf links lead to. Each is a page of its own with a
/// fixed app bar: the person's bots, the agents on the market, the apps on
/// the market, and the themes.
Future<void> _page(
  BuildContext context,
  String title,
  Widget Function(BuildContext) body, {
  List<Widget> Function(BuildContext)? actions,
}) => showPageOrDock(
  context,
  (context) => Scaffold(
      appBar: PageAppBar(title: Text(title), actions: actions?.call(context)),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: body(context),
        ),
      ),
    ),
);

/// The way from the market pages to the person's own bots.
Widget _myBotsAction(BuildContext context, AppDependencies deps) => IconButton(
  tooltip: exploreText(context, 'My bots', 'ربات‌های من'),
  onPressed: () => showMyBotsPage(context, deps),
  icon: const Icon(Icons.smart_toy_outlined),
);

/// The person's own bots, with creating a new one.
Future<void> showMyBotsPage(BuildContext context, AppDependencies deps) => _page(
  context,
  exploreText(context, 'My bots', 'ربات‌های من'),
  (_) => AgentsScreen(dependencies: deps, embedded: true),
);

/// Agents on the market: search, categories, Get.
Future<void> showAgentsPage(BuildContext context, AppDependencies deps) => _page(
  context,
  context.l10n.data('Agents'),
  (_) => MarketScreen(dependencies: deps, embedded: true, kind: 'agent'),
  actions: (context) => [_myBotsAction(context, deps)],
);

/// Apps on the market: search, categories, Get.
Future<void> showAppsPage(BuildContext context, AppDependencies deps) => _page(
  context,
  context.l10n.data('Apps'),
  (_) => MarketScreen(dependencies: deps, embedded: true, kind: 'tool'),
  actions: (context) => [_myBotsAction(context, deps)],
);

/// Themes: the ones that ship with Decillion and the Store's.
Future<void> showThemesPage(BuildContext context, AppDependencies deps) => _page(
  context,
  context.l10n.themes,
  (_) => ThemesStoreScreen(dependencies: deps, embedded: true),
);
