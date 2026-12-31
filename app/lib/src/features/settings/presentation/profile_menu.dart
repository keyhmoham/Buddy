import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart' show shortAccountId;
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../account/data/account_reads.dart';

enum AccountAction { wallet, agents, devices, developer, admin, settings, logout }

/// Opens the profile menu. On desktop it is a small menu of the shortcuts
/// Settings does not cover (wallet, developer API, and admin API), pinned to
/// [anchor] when that is the control that opened it. On phones outside Home
/// it is a bottom sheet. Home's phone shell shows the same body as the third
/// tab ("You") instead. Chats stay on the home Chats tab — the menu has no
/// Messages shortcut.
Future<void> showProfileMenu(BuildContext context, {BuildContext? anchor}) async {
  final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
  final AccountAction? action;
  if (!compact) {
    action = await showAppPicker<AccountAction>(
      context: context,
      anchor: anchor,
      maxWidth: 248,
      maxHeight: 280,
      builder: (menuContext) => _DesktopAccountMenu(
        showAdmin: context.read(sessionProvider).isAdmin,
        onSelect: (a) => Navigator.pop(menuContext, a),
      ),
    );
    if (action != null && context.mounted) {
      await dispatchProfileAction(context, action);
    }
    return;
  }
  action = await showAppSheet<AccountAction>(
    context,
    ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
      child: SingleChildScrollView(
        child: Builder(
          builder: (sheetContext) {
            return ProfileMenuBody(
              showAdmin: context.read(sessionProvider).isAdmin,
              onSelect: (a) => Navigator.pop(sheetContext, a),
            );
          },
        ),
      ),
    ),
    isScrollControlled: true,
  );
  if (action != null && context.mounted) {
    await dispatchProfileAction(context, action);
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
      (action: AccountAction.wallet, icon: AppIcons.wallet, label: appL10n.data('Wallet')),
      (
        action: AccountAction.agents,
        icon: AppIcons.bot,
        label: inlineText(context, 'Your agents & apps', 'عامل‌ها و برنامه‌های شما'),
      ),
      (action: AccountAction.developer, icon: AppIcons.code, label: appL10n.data('Developer API')),
      if (showAdmin) (action: AccountAction.admin, icon: AppIcons.shieldUser, label: appL10n.data('Admin API')),
    ];
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items) QuietTile(icon: item.icon, label: item.label, onTap: () => onSelect(item.action)),
        ],
      ),
    );
  }
}

/// Opens one of the account's places, or signs out.
Future<void> dispatchProfileAction(BuildContext context, AccountAction action) {
  // The menu it was picked in can be gone by now.
  final at = appNavigatorKey.currentContext ?? context;
  final path = switch (action) {
    AccountAction.wallet => AppPaths.account(),
    AccountAction.agents => AppPaths.myAgents(),
    AccountAction.devices => AppPaths.devices,
    AccountAction.developer => AppPaths.developer(),
    AccountAction.admin => AppPaths.admin(),
    AccountAction.settings => AppPaths.settings,
    AccountAction.logout => '',
  };
  if (path.isEmpty) return at.read(sessionProvider.notifier).logout();
  return AppRoutes.current.open(at, path);
}

/// The menu's body on a phone: the account, then its places, then log out.
class ProfileMenuBody extends ConsumerWidget {
  const ProfileMenuBody({super.key, required this.showAdmin, required this.onSelect});
  final bool showAdmin;
  final ValueChanged<AccountAction> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.read(sessionProvider).session;
    final handle = session?.handle ?? 'guest';
    Widget? entry(String id) => switch (id) {
      FeatureSlots.profileWallet => QuietTile(
        icon: AppIcons.wallet,
        label: context.l10n.wallet,
        trailing: const _WalletBalance(),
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
                  avatar: ref.read(sessionProvider).avatar,
                  name: handle,
                  size: context.metrics.avatar,
                  subject: context.l10n.profilePicture,
                  enabled: session?.isLoggedIn ?? false,
                  identity: HaloRingCache.person(session?.accountId ?? ''),
                  onChanged: ref.read(sessionProvider.notifier).setAvatar,
                ),
                title: '@$handle',
                titleDirection: TextDirection.ltr,
                mark: showAdmin ? AppTag(context.l10n.admin) : null,
                subtitle: Text(
                  session == null ? context.l10n.signedOut : shortAccountId(session.accountId),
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
                  id == FeatureSlots.profileSettings ? tile : ThemeSlotHost(slot: id, child: tile),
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
class _WalletBalance extends ConsumerWidget {
  const _WalletBalance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(walletProvider).value;
    if (w == null) return const SizedBox.shrink();
    return Text(context.l10n.creditsAvailable(w.available), style: AppRow.subtitleStyle(context));
  }
}
