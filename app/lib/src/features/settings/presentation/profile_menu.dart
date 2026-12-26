import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/docked_panel.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart' show shortAccountId;
import '../../../design/widgets/sky_ui.dart';
import '../../../domain/models/bot.dart' show Wallet;
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../account/presentation/account_panel.dart';
import '../../admin/presentation/admin_screen.dart' deferred as admin;
import '../../developer/presentation/developer_console.dart'
    deferred as developer;
import 'settings_screen.dart'
    deferred as settings_ui;
import 'widgets/devices_panel.dart'
    deferred as devices_ui;
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../account/presentation/account_area.dart';

// The menu's screens load on first use, each once (DeferredLoader).
final _developerConsole = DeferredLoader(() => developer.loadLibrary());
final _adminConsole = DeferredLoader(() => admin.loadLibrary());
final _settingsScreen = DeferredLoader(() => settings_ui.loadLibrary());

/// Opens Settings on its Messengers page, where accounts are connected.
Future<void> openMessengerSettings(
  BuildContext context,
  AppDependencies dependencies,
) async {
  await _settingsScreen.ensure();
  if (!context.mounted) return;
  // A phone pushes the page; a wide screen slides it in as a panel, like the app's other panels. Pushed on the chats pane's own
  // navigator it was squeezed into that narrow column.
  await showPageOrDock(
    context,
    (_) => PlaceAccent(ColorProps.settings, child: settings_ui.SettingsScreen(
      dependencies: dependencies,
      openMessengers: true,
    )),
    barrierLabel: appL10n.data('Close messengers'),
  );
}

final _devicesPanel = DeferredLoader(() => devices_ui.loadLibrary());

/// Loads the profile menu's screens (developer console, admin
/// console, settings, devices).
Future<void> loadProfileScreens() async {
  await Future.wait([
    for (final loader in [
      _developerConsole,
      _adminConsole,
      _settingsScreen,
      _devicesPanel,
    ])
      loader.ensure() ?? Future<void>.value(),
  ]);
}

/// The phone You tab: Settings' hub (account card, every settings section,
/// Wallet, Developer API, admin, theme pages, Log out) as one page. Settings
/// loads on first show, so the tab keeps the previous body meanwhile.
class YouSettingsTab extends StatefulWidget {
  const YouSettingsTab({
    super.key,
    required this.dependencies,
    required this.topInset,
    required this.bottomInset,
    this.onOpenWidgets,
    this.paneTop,
  });

  final AppDependencies dependencies;

  /// See [SettingsScreen.paneTop].
  final Widget? paneTop;
  final double topInset;
  final double bottomInset;

  /// Opens the widgets and windows the person pinned.
  final VoidCallback? onOpenWidgets;

  @override
  State<YouSettingsTab> createState() => _YouSettingsTabState();
}

class _YouSettingsTabState extends State<YouSettingsTab> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    final loading = _settingsScreen.ensure();
    if (loading != null) {
      loading.then<void>(
        (_) {
          if (mounted) setState(() {});
        },
        onError: (Object e) {
          if (mounted) setState(() => _error = e);
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_settingsScreen.isLoaded) {
      return Padding(
        padding: EdgeInsets.only(top: widget.topInset),
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Text(context.l10n.couldnTOpen(_error!)),
        ),
      );
    }
    final deps = widget.dependencies;
    return PlaceAccent(ColorProps.settings, child: settings_ui.SettingsScreen(
      paneTop: widget.paneTop,
      dependencies: deps,
      embedded: true,
      topInset: widget.topInset,
      bottomInset: widget.bottomInset,
      onOpenDeveloper: () => unawaited(
        dispatchProfileAction(context, deps, AccountAction.developer),
      ),
      onLogOut: () =>
          unawaited(dispatchProfileAction(context, deps, AccountAction.logout)),
      profileItems: [
        if (widget.onOpenWidgets != null)
          QuietTile(
            icon: AppIcons.miniApps,
            label: context.l10n.widgetsWindows,
            onTap: widget.onOpenWidgets,
          ),
        for (final island in themeUiOf(
          context,
        ).islandsFor(ThemeIslandPlacement.profile))
          ThemeSlotHost(
            slot: island.id,
            child: QuietTile(
              icon: island.iconData,
              label: island.title,
              onTap: () => openThemeIslandPage(context, island),
            ),
          ),
      ],
    ));
  }
}

enum AccountAction { wallet, devices, developer, admin, settings, logout }

/// Opens the profile menu. On desktop it is a small menu of the shortcuts
/// Settings does not cover (wallet, developer API, and admin API), pinned to
/// [anchor] when that is the control that opened it. On phones outside Home
/// it is a bottom sheet. Home's phone shell shows the same body as the third
/// tab ("You") instead. Chats stay on the home Chats tab — the menu has no
/// Messages shortcut.
Future<void> showProfileMenu(
  BuildContext context,
  AppDependencies dependencies, {
  BuildContext? anchor,
}) async {
  final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
  final AccountAction? action;
  if (!compact) {
    action = await showAppPicker<AccountAction>(
      context: context,
      anchor: anchor,
      maxWidth: 248,
      maxHeight: 280,
      builder: (menuContext) => _DesktopAccountMenu(
        showAdmin: dependencies.sessionController.isAdmin,
        onSelect: (a) => Navigator.pop(menuContext, a),
      ),
    );
    if (action != null) {
      await dispatchProfileAction(context, dependencies, action);
    }
    return;
  }
  action = await showAppSheet<AccountAction>(
    context,
    ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .92,
      ),
      child: SingleChildScrollView(
        child: Builder(
          builder: (sheetContext) {
            return ProfileMenuBody(
              dependencies: dependencies,
              showAdmin: dependencies.sessionController.isAdmin,
              onSelect: (a) => Navigator.pop(sheetContext, a),
            );
          },
        ),
      ),
    ),
    isScrollControlled: true,
  );
  if (action != null) {
    await dispatchProfileAction(context, dependencies, action);
  }
}

/// Shortcuts that stay on the desktop account button. Store, devices,
/// settings and sign-out live in the Settings tab.
class _DesktopAccountMenu extends StatelessWidget {
  const _DesktopAccountMenu({required this.showAdmin, required this.onSelect});

  final bool showAdmin;
  final ValueChanged<AccountAction> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = <({AccountAction action, IconData icon, String label})>[
      (
        action: AccountAction.wallet,
        icon: AppIcons.wallet,
        label: appL10n.data('Wallet'),
      ),
      (
        action: AccountAction.developer,
        icon: AppIcons.code,
        label: appL10n.data('Developer API'),
      ),
      if (showAdmin)
        (
          action: AccountAction.admin,
          icon: AppIcons.shieldUser,
          label: appL10n.data('Admin API'),
        ),
    ];
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            QuietTile(
              icon: item.icon,
              label: item.label,
              onTap: () => onSelect(item.action),
            ),
        ],
      ),
    );
  }
}

/// Prefer the app navigator — You-tab builder contexts can be deactivated
/// while a deferred library loads (theme sync rebuilds the shell).
BuildContext? _navContext(BuildContext fallback) {
  final nav = appNavigatorKey.currentContext;
  if (nav != null && nav.mounted) return nav;
  return fallback.mounted ? fallback : null;
}

Future<void> dispatchProfileAction(
  BuildContext context,
  AppDependencies dependencies,
  AccountAction action,
) async {
  try {
    switch (action) {
      case AccountAction.wallet:
        final ctx = _navContext(context);
        if (ctx == null) return;
        await showAccountPanel(ctx, dependencies, AccountArea.wallet);
        return;
      case AccountAction.devices:
        await _devicesPanel.ensure();
        final ctx = _navContext(context);
        if (ctx == null) return;
        await devices_ui.showDevicesPanel(ctx, dependencies);
        return;
      case AccountAction.developer:
        await _developerConsole.ensure();
        final ctx = _navContext(context);
        if (ctx == null) return;
        await Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                developer.DeveloperConsole(service: dependencies.service),
          ),
        );
        return;
      case AccountAction.admin:
        await _adminConsole.ensure();
        final ctx = _navContext(context);
        if (ctx == null) return;
        await Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) => PlaceAccent(ColorProps.admin, child: admin.AdminScreen(dependencies: dependencies)),
          ),
        );
        return;
      case AccountAction.settings:
        await _settingsScreen.ensure();
        final ctx = _navContext(context);
        if (ctx == null) return;
        await Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PlaceAccent(ColorProps.settings, child: settings_ui.SettingsScreen(dependencies: dependencies)),
          ),
        );
        return;
      case AccountAction.logout:
        await dependencies.sessionController.logout();
        return;
    }
  } catch (e) {
    final ctx = _navContext(context);
    if (ctx == null) return;
    ScaffoldMessenger.of(
      ctx,
    ).showSnackBar(SnackBar(content: Text(context.l10n.couldnTOpen(e))));
  }
}

/// The menu's body on a phone: the account, then its places, then log out.
class ProfileMenuBody extends StatelessWidget {
  const ProfileMenuBody({
    super.key,
    required this.dependencies,
    required this.showAdmin,
    required this.onSelect,
  });

  final AppDependencies dependencies;
  final bool showAdmin;
  final ValueChanged<AccountAction> onSelect;

  @override
  Widget build(BuildContext context) {
    final session = dependencies.sessionController.session;
    final handle = session?.handle ?? 'guest';
    Widget? entry(String id) => switch (id) {
      FeatureSlots.profileWallet => QuietTile(
        icon: AppIcons.wallet,
        label: context.l10n.wallet,
        trailing: _WalletBalance(dependencies: dependencies),
        onTap: () => onSelect(AccountAction.wallet),
      ),
      FeatureSlots.profileSettings => QuietTile(
        icon: AppIcons.settings,
        label: context.l10n.settings,
        onTap: () => onSelect(AccountAction.settings),
      ),
      FeatureSlots.profileDevices => QuietTile(
        icon: AppIcons.monitorSmartphone,
        label: context.l10n.devices,
        onTap: () => onSelect(AccountAction.devices),
      ),
      FeatureSlots.profileDeveloper => QuietTile(
        icon: AppIcons.code,
        label: context.l10n.developerApi,
        onTap: () => onSelect(AccountAction.developer),
      ),
      FeatureSlots.profileAdmin when showAdmin => QuietTile(
        icon: AppIcons.shieldUser,
        label: context.l10n.adminConsole,
        onTap: () => onSelect(AccountAction.admin),
      ),
      _ => switch (themeIslandOf(context, id)) {
        final island? => QuietTile(
          icon: island.iconData,
          label: island.title,
          onTap: () => openThemeIslandPage(context, island),
        ),
        null => null,
      },
    };
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListCard(
            children: [
              AppRow(
                leading: AvatarEditor(
                  service: dependencies.service,
                  avatar: dependencies.sessionController.avatar,
                  name: handle,
                  size: context.metrics.avatar,
                  subject: context.l10n.profilePicture,
                  enabled: session?.isLoggedIn ?? false,
                  identity: HaloRingCache.person(session?.accountId ?? ''),
                  onChanged: dependencies.sessionController.setAvatar),
                title: '@$handle',
                titleDirection: TextDirection.ltr,
                mark: showAdmin
                    ? SoftMetaChip(label: context.l10n.admin)
                    : null,
                subtitle: Text(
                  session == null
                      ? context.l10n.signedOut
                      : shortAccountId(session.accountId),
                  style: AppRow.subtitleStyle(context),
                ),
              ),
            ],
          ),
          SizedBox(height: context.space(12)),
          QuietList(
            children: [
              for (final id in profileEntriesOf(context))
                if (entry(id) case final tile?)
                  // The settings are the way back from a theme: it does not
                  // draw over them.
                  id == FeatureSlots.profileSettings
                      ? tile
                      : ThemeSlotHost(slot: id, child: tile),
            ],
          ),
          SizedBox(height: context.space(12)),
          QuietList(
            children: [
              QuietTile(
                icon: AppIcons.logOut,
                label: context.l10n.logOut,
                danger: true,
                onTap: () => onSelect(AccountAction.logout),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The credits left, at the end of the Wallet row. Nothing until they load,
/// and nothing if the wallet cannot be read.
class _WalletBalance extends StatefulWidget {
  const _WalletBalance({required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<_WalletBalance> createState() => _WalletBalanceState();
}

class _WalletBalanceState extends State<_WalletBalance> {
  late final Future<Wallet> _wallet = widget.dependencies.service.fetchWallet();

  @override
  Widget build(BuildContext context) => FutureBuilder<Wallet>(
    future: _wallet,
    builder: (context, snap) {
      final w = snap.data;
      if (w == null) return const SizedBox.shrink();
      return Text(
        context.l10n.creditsAvailable(w.available),
        style: AppRow.subtitleStyle(context),
      );
    },
  );
}
