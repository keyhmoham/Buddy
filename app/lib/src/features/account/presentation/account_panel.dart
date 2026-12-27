import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../data/services/push_notification_service.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bale_pay.dart';
import '../data/account_reads.dart';
import '../domain/account_area.dart';
import 'account_area_look.dart';
import 'account_forms.dart';
import 'account_hub_content.dart';
import 'bale_pay_panel.dart';

/// Opens one account area as a modal panel.
Future<void> showAccountPanel(
        BuildContext context, AccountArea area) =>
    showFloatingPanel(
        context, AccountPanel(area: area),
        maxWidth: area == AccountArea.invitations ? 760 : 1000);

/// One account area (invitations, wallet, usage or account), backed directly
/// by the platform action contract.
class AccountPanel extends ConsumerStatefulWidget {
  const AccountPanel({
    super.key,
    required this.area,
    this.embedded = false,
  });
  final AccountArea area;

  /// Draw the area in the settings page instead of a modal panel.
  final bool embedded;

  @override
  ConsumerState<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends ConsumerState<AccountPanel> {
  AccountArea get _area => widget.area;

  Future<void> _refresh() async {
    ref.invalidate(accountAreaProvider(_area));
    await ref.read(accountAreaProvider(_area).future);
  }

  Future<void> buyWithBale(BalePayInfo balePay) async {
    final api = ref.read(balePayProvider);
    if (api == null || !balePay.canBuy) return;
    await showBalePayPanel(context, api: api, info: balePay, onCredited: () {
      if (mounted) unawaited(_refresh());
    });
  }

  Future<void> run(AccountCall endpoint) async {
    final request = await showAccountActionForm(
      context,
      namespace: endpoint.namespace,
      action: endpoint.action,
      initialBody: endpoint.body,
    );
    if (request == null || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).invokeAction(
          endpoint.namespace, endpoint.action,
          body: request, timeout: const Duration(minutes: 10));
      if (!mounted) return;
      context.showMessage(inLanguage('${endpoint.label} completed', '${appL10n.data(endpoint.label)} انجام شد'));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      context.showMessage('${endpoint.label}: $error');
    }
  }

  Future<void> setNotifications(bool enabled) async {
    try {
      final notifications = ref.read(sessionProvider.notifier).notifications;
      final bool changed;
      if (enabled) {
        changed = await notifications.enable();
      } else {
        await notifications.disable();
        changed = true;
      }
      if (!mounted) return;
      context.showMessage(changed
              ? context.l10n.notifications2(enabled ? 'enabled' : 'disabled')
              : context.l10n.notificationPermissionWasNotGranted);
    } catch (error) {
      if (mounted) {
        context.showMessage(context.l10n.notificationUpdateFailed(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final area = _area;
    final results = ref.watch(accountAreaProvider(area)).value;
    // The wallet offers Bale only once the server says it takes payments.
    final balePay = area == AccountArea.wallet
        ? ref.watch(balePayInfoProvider).value ?? BalePayInfo.off
        : BalePayInfo.off;
    final body = results == null
        ? (widget.embedded
            ? const SettingsLoading()
            : const SkeletonPage(padding: EdgeInsets.zero))
        : AccountHubContent(
            key: ValueKey(area),
            area: area,
            results: results,
            shrinkWrap: widget.embedded,
            onAction: (namespace, action, body) =>
                run(AccountCall(namespace, action, body)),
            onNotifications: setNotifications,
            notificationsSupported: PushNotificationService.supported,
            balePay: balePay,
            onBalePay: () => buyWithBale(balePay),
          );
    if (widget.embedded) {
      return SettingsRefreshHook(onRefresh: _refresh, child: body);
    }
    return PanelScaffold(
      compact: compact,
      header: PanelHeader(
        icon: area.icon,
        title: area.label,
        subtitle: area.description,
        onClose: () => Navigator.pop(context),
        actions: [
          IconButton(
              onPressed: _refresh,
              tooltip: context.l10n.refresh,
              icon: const Icon(AppIcons.refreshCw))
        ],
      ),
      body: body,
    );
  }
}
