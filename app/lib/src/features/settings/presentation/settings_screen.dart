import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/platform/platform_mode.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/format_bytes.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/messengers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/app_settings.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/accent_choices.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/brand/app_brand.dart';
import '../../../shared/links/legal_links.dart';
import '../../../shared/links/marketing_links.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../account/domain/account_area.dart';
import '../../account/presentation/account_panel.dart';
import '../../assistant/presentation/assistant.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/connected_messengers_page.dart';
import '../../posts/presentation/my_profile.dart';
import '../data/device_cache.dart';
import '../data/my_preferences.dart';
import 'settings_pane.dart';
import 'settings_parts.dart';
import 'widgets/devices_panel.dart';
import 'widgets/notify_prefs_panel.dart';
import 'widgets/privacy_settings_panel.dart';

part 'settings_screen/hub.dart';
part 'settings_screen/panes.dart';
part 'settings_screen/preferences.dart';
part 'settings_screen/state.dart';

/// The settings: the list of their pages, or one of them ([pane]).
///
/// Each page has an address, and the list opens a page by it. What is beside
/// what is not decided here but by the window (see `docs/routing.md`).
class SettingsScreen extends ConsumerStatefulWidget {
  /// The list: the account, a row for every page, and what the app adds.
  const SettingsScreen.hub({
    super.key,
    this.selected,
    this.top,
    this.topInset = 0,
    this.bottomInset = 0,
    this.onOpenDeveloper,
    this.onOpenAgents,
    this.onLogOut,
    this.profileItems = const [],
  }) : pane = null,
       beside = false;

  /// One page. [beside] the list it has no way back and heads the account with
  /// its card.
  const SettingsScreen.page(SettingsPane this.pane, {super.key, this.beside = false})
    : selected = null,
      top = null,
      topInset = 0,
      bottomInset = 0,
      onOpenDeveloper = null,
      onOpenAgents = null,
      onLogOut = null,
      profileItems = const [];

  /// The page shown; null for the list.
  final SettingsPane? pane;
  final bool beside;

  /// The page open beside the list, which its row marks.
  final SettingsPane? selected;

  /// The title over the list where it is a page beside the rail.
  final Widget? top;

  /// Room for the floating bars of a phone's home.
  final double topInset;
  final double bottomInset;

  final VoidCallback? onOpenDeveloper;

  /// Row for the agents and apps the person made.
  final VoidCallback? onOpenAgents;
  final VoidCallback? onLogOut;

  /// More rows, such as the pages of the theme.
  final List<Widget> profileItems;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends _SettingsScreenBase
    with _SettingsScreenPreferences, _SettingsScreenHub, _SettingsScreenPanes {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pane = widget.pane, top = widget.top;
      // One centered column, by the room there is and not by the window: a
      // docked panel is narrower.
      final column = math.max(box.maxWidth < 600 ? 16.0 : AppWindowClass.of(context).margin, (box.maxWidth - 840) / 2);
      if (pane != null) return widget.beside ? _pageBeside(context, box, pane) : _page(context, column, pane);
      final isAdmin = ref.watch(sessionProvider.select((s) => s.isAdmin));
      if (top == null) return _hub(context, column, isAdmin);
      final pad = widget.selected == null ? AppLayout.columnMargin(context, box.maxWidth) : context.metrics.gutter;
      return SafeArea(
        child: ScrollEdges(
          inset: EdgeInsets.fromLTRB(pad, context.metrics.barTop, pad, 0),
          top: top,
          child: _hub(context, pad, isAdmin),
        ),
      );
    },
  );
}

/// The title a settings page carries.
String _titleOf(SettingsPane pane) => switch (pane) {
  SettingsPane.account => appL10n.accountSignIn,
  SettingsPane.profile => appL10n.data('Profile'),
  SettingsPane.appearance => appL10n.data('Appearance'),
  SettingsPane.wallet => appL10n.data('Wallet'),
  SettingsPane.assistant => appL10n.data('Setup'),
  SettingsPane.connections => appL10n.data('Connections'),
  SettingsPane.messengers => appL10n.data('Messengers'),
  SettingsPane.agents => appL10n.agentsActions,
  SettingsPane.notifications => appL10n.data('Notifications'),
  SettingsPane.privacy => appL10n.privacySecurity,
  SettingsPane.devices => appL10n.data('Devices'),
  SettingsPane.storage => appL10n.storageData,
  SettingsPane.about => appL10n.aboutTooti,
};
