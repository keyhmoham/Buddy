import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/format_bytes.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/messengers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/app_settings.dart';
import '../../../design/theme/place_accent.dart';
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
import '../../../shared/links/marketing_links.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../account/domain/account_area.dart';
import '../../account/presentation/account_panel.dart';
import '../../admin/presentation/admin_screen.dart';
import '../../assistant/presentation/assistant.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/connected_messengers_page.dart';
import '../../posts/presentation/my_profile.dart';
import '../../store/presentation/store_pages.dart';
import '../data/device_cache.dart';
import '../data/my_preferences.dart';
import 'settings_parts.dart';
import 'widgets/devices_panel.dart';
import 'widgets/notify_prefs_panel.dart';
import 'widgets/privacy_settings_panel.dart';

part 'settings_screen/hub.dart';
part 'settings_screen/panes.dart';
part 'settings_screen/preferences.dart';
part 'settings_screen/state.dart';

enum _SettingsPane {
  account,
  profile,
  appearance,
  wallet,
  assistant,
  connections,
  messengers,
  agents,
  notifications,
  privacy,
  devices,
  storage,
  about,
  admin,
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.openMessengers = false,
    this.embedded = false,
    this.topInset = 0,
    this.bottomInset = 0,
    this.onOpenDeveloper,
    this.onOpenAgents,
    this.onLogOut,
    this.profileItems = const [],
    this.paneTop,
  }) : _only = null;

  /// One settings page on its own (Back leaves it): what a row of the
  /// embedded hub opens.
  const SettingsScreen._page(this._only)
    : openMessengers = false,
      embedded = false,
      topInset = 0,
      bottomInset = 0,
      onOpenDeveloper = null,
      onOpenAgents = null,
      onLogOut = null,
      paneTop = null,
      profileItems = const [];

  /// The phone You tab: the settings hub (account card + sectioned rows,
  /// plus Developer API and Log out) with no app bar of its own. Rows open
  /// their page on the app navigator. [topInset]/[bottomInset] clear the
  /// floating bars of the home shell.
  final bool embedded;
  final double topInset;
  final double bottomInset;

  /// Developer API row of the embedded hub (the console is a deferred screen
  /// owned by the profile menu).
  final VoidCallback? onOpenDeveloper;

  /// Row of the embedded hub for the agents and apps the person made.
  final VoidCallback? onOpenAgents;

  /// Log out row of the embedded hub.
  final VoidCallback? onLogOut;

  /// Extra rows for the embedded hub (theme-declared profile pages).
  final List<Widget> profileItems;

  /// The title over the embedded hub where it is a page beside the rail. A
  /// wide window then opens the rows beside the hub.
  final Widget? paneTop;

  final _SettingsPane? _only;

  /// Opens straight on the Messengers page (connect / manage accounts).
  final bool openMessengers;
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends _SettingsScreenBase
    with _SettingsScreenPreferences, _SettingsScreenHub, _SettingsScreenPanes {
  @override
  void initState() {
    super.initState();
    if (widget.openMessengers) {
      _pane = _SettingsPane.messengers;
      _mobilePane = _SettingsPane.messengers;
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final windowClass = AppWindowClass.fromWidth(width);
    // Below the large class, keep one centered column. Large and wider use
    // a section list beside the active section.
    final split = AppWindowScope.supportingPane(context);
    final side = split ? AppLayout.gutterWidth : math.max(windowClass.margin, (width - 840) / 2);
    final isAdmin = ref.watch(sessionProvider.select((s) => s.isAdmin));

    // Opened from a shortcut (the Connect messengers button) it is one page with a Back that leaves it, at any width:
    // the phone's page, not the whole Settings with its section list.
    final only = widget._only;
    if (only != null) {
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        body: LayoutBuilder(
          builder: (context, box) => _buildDetail(
            context,
            math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
            only,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    final paneTop = widget.paneTop;
    if (widget.embedded && !(split && paneTop != null)) {
      return LayoutBuilder(
        builder: (context, box) {
          if (paneTop == null) {
            return _buildHub(
              context,
              math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
              isAdmin,
            );
          }
          final pad = AppLayout.columnMargin(context, box.maxWidth);
          return _hubPane(context, pad, isAdmin, paneTop);
        },
      );
    }
    if (widget.openMessengers) {
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        // Centered by the room it is given (a docked panel is narrower than the window), not by the window's width.
        body: LayoutBuilder(
          builder: (context, box) => _buildDetail(
            context,
            math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
            _SettingsPane.messengers,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }

    if (!split) return _buildMobile(context, side, isAdmin);

    final page = SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final pad = AppLayout.columnMargin(context, box.maxWidth);
          return CustomScrollView(
            key: ValueKey(_pane),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, context.metrics.barTop, pad, 0),
                sliver: SliverToBoxAdapter(
                  child: PageTop(
                    title: _titleOf(_pane),
                    actions: [
                      if (_pane == _SettingsPane.messengers) goToAddMessenger(context, _addMessenger),
                      if (_refreshable.contains(_pane))
                        RoundAction(
                          icon: AppIcons.refreshCw,
                          tooltip: context.l10n.refresh,
                          onPressed: _refresh.refreshAll,
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, context.space(AppSpacing.xl)),
                sliver: SliverList.list(children: [_paneBody(_pane, split: true)]),
              ),
            ],
          );
        },
      ),
    );
    return Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: AppLayout.supportingPaneWidth,
            child: paneTop == null
                ? _buildHub(context, context.metrics.gutter, isAdmin, split: true)
                : _hubPane(context, context.metrics.gutter, isAdmin, paneTop, split: true),
          ),
          VerticalDivider(width: 1, thickness: 1, color: context.palette.paneLine),
          Expanded(child: page),
        ],
      ),
    );
  }
}

/// The title a settings page carries.
String _titleOf(_SettingsPane pane) => switch (pane) {
  _SettingsPane.account => appL10n.accountSignIn,
  _SettingsPane.profile => appL10n.data('Profile'),
  _SettingsPane.appearance => appL10n.data('Appearance'),
  _SettingsPane.wallet => appL10n.data('Wallet'),
  _SettingsPane.assistant => appL10n.data('Setup'),
  _SettingsPane.connections => appL10n.data('Connections'),
  _SettingsPane.messengers => appL10n.data('Messengers'),
  _SettingsPane.agents => appL10n.agentsActions,
  _SettingsPane.notifications => appL10n.data('Notifications'),
  _SettingsPane.privacy => appL10n.privacySecurity,
  _SettingsPane.devices => appL10n.data('Devices'),
  _SettingsPane.storage => appL10n.storageData,
  _SettingsPane.about => appL10n.aboutTooti,
  _SettingsPane.admin => appL10n.adminConsole,
};
