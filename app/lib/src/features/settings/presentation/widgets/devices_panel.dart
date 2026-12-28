import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/device_meta.dart';
import '../../../../core/network/session_store.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_tag.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/settings_read.dart';

/// Settings → Active sessions: every place this account is signed in.
Future<void> showDevicesPanel(BuildContext context) => showFloatingPanel(context, const DevicesPanel(), maxWidth: 560);

/// Where the person is signed in. This device says what it is first, so that
/// the others see its name.
final _devicesProvider = FutureProvider.autoDispose<List<DeviceSession>>((ref) async {
  final service = ref.watch(buddyServiceProvider);
  try {
    await service.sessionUpdate(meta: thisDeviceMeta());
  } catch (_) {
    // The list is there without it.
  }
  return (await service.sessionsList()).sessions;
});

class DevicesPanel extends ConsumerStatefulWidget {
  const DevicesPanel({super.key, this.embedded = false});

  /// Draw the sessions in the settings page instead of a floating panel.
  final bool embedded;

  @override
  ConsumerState<DevicesPanel> createState() => _DevicesPanelState();
}

class _DevicesPanelState extends ConsumerState<DevicesPanel> {
  /// Someone is being signed out.
  bool _busy = false;

  Future<void> _refresh() => ref.refresh(_devicesProvider.future);

  Future<void> _revoke({DeviceSession? session, bool others = false}) async {
    // Signing this device out must not depend on the panel being open.
    final signedIn = ref.read(sessionProvider.notifier);
    setState(() => _busy = true);
    try {
      await ref.read(buddyServiceProvider).sessionRevoke(session: session?.id, others: others);
      if (session?.current ?? false) {
        await signedIn.logout();
        if (mounted) await Navigator.of(context).maybePop();
        return;
      }
      if (mounted) await _refresh();
    } catch (e) {
      say(appL10n.couldnTUpdateDevices(errorText(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRevoke(DeviceSession session) async {
    final ok = await askFirst(
      context,
      title: context.l10n.signOut2(session.title),
      text: context.l10n.thatDeviceWillNeedToSign,
      action: context.l10n.signOut,
      danger: true,
    );
    if (ok) await _revoke(session: session);
  }

  Future<void> _confirmRevokeOthers() async {
    final ok = await askFirst(
      context,
      title: context.l10n.signOutEveryOtherDevice,
      text: context.l10n.thisDeviceStaysSignedInThe,
      action: context.l10n.signOutOthers,
      danger: true,
    );
    if (ok) await _revoke(others: true);
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(_devicesProvider);
    final sessions = read.value;
    final others = sessions?.where((s) => !s.current).length ?? 0;
    final list = SettingsRead(
      read: read,
      onRefresh: _refresh,
      children: [
        SettingsGroup(
          caption: sessions == null ? context.l10n.signedIn : context.l10n.signedIn2(sessions.length),
          footer: context.l10n.eachDeviceHasItsOwnKey,
          children: switch (sessions) {
            null => const [SettingsLoading()],
            [] => [
              SettingsEmpty(
                icon: AppIcons.monitorSmartphone,
                title: context.l10n.noActiveSessions,
                message: context.l10n.signInOnAPhoneOr,
              ),
            ],
            _ => [
              for (final s in sessions)
                _SessionTile(session: s, busy: _busy, onSignOut: s.current ? null : () => _confirmRevoke(s)),
            ],
          },
        ),
        if (others > 0)
          SettingsGroup(
            children: [
              QuietTile(
                icon: AppIcons.monitorSmartphone,
                label: context.l10n.signOutOtherDevices,
                subtitle: context.l10n.keepOnlyThisDeviceSignedIn,
                danger: true,
                onTap: _busy ? null : _confirmRevokeOthers,
              ),
            ],
          ),
      ],
    );
    if (widget.embedded) return list;
    return PanelScaffold(
      header: PanelHeader(
        title: context.l10n.devices,
        subtitle: context.l10n.everyPlaceThisAccountIsSigned,
        onClose: () => Navigator.pop(context),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), child: list),
      ),
    );
  }
}

/// One signed-in device in settings: icon well, name, last seen, and either
/// a "This device" pill or a Sign out action.
class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.busy, this.onSignOut});

  final DeviceSession session;
  final bool busy;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return QuietTile(
      icon: session.current ? AppIcons.smartphone : AppIcons.monitorSmartphone,
      label: session.title,
      subtitle: session.subtitle,
      trailing: session.current
          ? AppTag(context.l10n.thisDevice, color: scheme.primary)
          : RowButton(label: context.l10n.signOut, onPressed: busy ? null : onSignOut),
    );
  }
}
