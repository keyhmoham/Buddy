// The settings load on first use, and a deferred class has no const constructor.
// ignore_for_file: prefer_const_constructors
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/navigation/deferred_destination.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import 'profile_menu.dart';
import 'settings_pane.dart';
import 'settings_screen.dart' deferred as settings;

/// The settings load on first use, for the list and every page together.
final _settings = DeferredLoader(() => settings.loadLibrary());

Future<void> loadSettings() async => _settings.ensure();

/// One page of the settings; [beside] the list it has no way back.
Widget settingsPage(SettingsPane pane, {bool beside = false}) => DeferredDestination(
  loader: _settings,
  builder: (_) => PlaceAccent(ColorProps.settings, child: settings.SettingsScreen.page(pane, beside: beside)),
);

/// The You page: the account card, a row for every page of the settings, the
/// wallet, the developer API, the administration, the pages of the theme and
/// signing out.
class YouPage extends StatelessWidget {
  const YouPage({super.key, this.selected, this.top, this.topInset = 0, this.bottomInset = 32});

  /// The page open beside it.
  final SettingsPane? selected;

  /// Its title, where it is a page beside the rail.
  final Widget? top;

  /// Room for the floating bars of a phone's home.
  final double topInset, bottomInset;

  @override
  Widget build(BuildContext context) => DeferredDestination(
    loader: _settings,
    builder: (context) => PlaceAccent(
      ColorProps.settings,
      child: settings.SettingsScreen.hub(
        selected: selected,
        top: top,
        topInset: topInset,
        bottomInset: bottomInset,
        onOpenAgents: () => unawaited(AppRoutes.current.open(context, AppPaths.myAgents())),
        onOpenDeveloper: () => unawaited(AppRoutes.current.open(context, AppPaths.developer())),
        onLogOut: () => unawaited(dispatchProfileAction(context, AccountAction.logout)),
        profileItems: [
          QuietTile(
            icon: AppIcons.music,
            label: inlineText(context, 'Music', 'موسیقی'),
            onTap: () => unawaited(AppRoutes.current.open(context, AppPaths.music)),
          ),
          QuietTile(
            icon: AppIcons.miniApps,
            label: context.l10n.widgetsWindows,
            onTap: () => unawaited(AppRoutes.current.open(context, AppPaths.widgets())),
          ),
          for (final island in themeUiOf(context).islandsFor(ThemeIslandPlacement.profile))
            ThemeSlotHost(
              slot: island.id,
              child: QuietTile(
                icon: island.iconData,
                label: island.title,
                onTap: () => openThemeIslandPage(context, island),
              ),
            ),
        ],
      ),
    ),
  );
}
