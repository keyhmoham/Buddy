import 'package:flutter/material.dart';

import '../../../core/utils/billing_units.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../domain/models/bale_pay.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../design/widgets/fleet_metric.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../admin/presentation/admin_widgets.dart';
import 'account_panel.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../design/widgets/halo_avatar.dart';
import '../../admin/presentation/admin_table.dart';
import '../../../design/widgets/quiet_list.dart';
import 'account_format.dart';
import '../../admin/presentation/admin_cards.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/customization/props/shape_props.dart';

part 'account_hub_content/overview.dart';
part 'account_hub_content/state.dart';
part 'account_hub_content/wallet.dart';

typedef AccountAction =
    Future<void> Function(
      String namespace,
      String action,
      Map<String, dynamic> initialBody,
    );

class AccountHubContent extends StatefulWidget {
  const AccountHubContent({
    super.key,
    required this.area,
    required this.results,
    required this.onAction,
    required this.onNotifications,
    required this.notificationsSupported,
    this.shrinkWrap = false,
    this.balePay = BalePayInfo.off,
    this.onBalePay,
  });
  final AccountArea area;
  final Map<String, dynamic> results;
  final AccountAction onAction;
  final ValueChanged<bool> onNotifications;
  final bool notificationsSupported;

  /// Size to the content so settings can scroll this area with the page.
  final bool shrinkWrap;

  /// What this server sells through Bale. The wallet offers it only when it can sell something.
  final BalePayInfo balePay;
  final VoidCallback? onBalePay;

  @override
  State<AccountHubContent> createState() => _AccountHubContentState();
}

class _AccountHubContentState extends _AccountHubContentBase
    with
        _AccountHubContentOverview,
        _AccountHubContentWallet {
  @override
  Widget build(BuildContext context) {
    if (widget.shrinkWrap) {
      // Settings: phone-width groups that flow with the page.
      return Column(
        key: ValueKey(widget.area),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (widget.area) {
            AccountArea.invitations => _invitations(),
            AccountArea.wallet => _walletGroups(),
            AccountArea.usage => _usageGroup(),
            AccountArea.account => _accountGroups(),
          },
        ],
      );
    }
    // A phone-width panel gets the same groups as settings, not the wide
    // tables (which clip and scroll sideways).
    if (MediaQuery.sizeOf(context).width < Breakpoints.compact &&
        widget.area != AccountArea.invitations) {
      return ListView(
        key: PageStorageKey('${widget.area.name}-compact'),
        padding: const EdgeInsets.only(top: 4, bottom: 28),
        children: [
          switch (widget.area) {
            AccountArea.wallet => _walletGroups(),
            AccountArea.usage => _usageGroup(),
            _ => _accountGroups(),
          },
        ],
      );
    }
    return _scrolling(context);
  }

  Widget _scrolling(BuildContext context) => ListView(
    key: PageStorageKey(widget.area.name),
    shrinkWrap: widget.shrinkWrap,
    physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
    padding: const EdgeInsets.only(top: 4, bottom: 28),
    children: [
      switch (widget.area) {
        AccountArea.invitations => _invitations(),
        AccountArea.wallet => _wallet(),
        AccountArea.usage => _usage(),
        AccountArea.account => _account(),
      },
    ],
  );
}

