import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/device_meta.dart';
import '../../../../core/network/session_store.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_card.dart';
import '../../../../shared/app_dependencies.dart';

/// Settings → Active sessions: every place this account is signed in.
Future<void> showDevicesPanel(
  BuildContext context,
  AppDependencies dependencies,
) => showFloatingPanel(
  context,
  DevicesPanel(dependencies: dependencies),
  maxWidth: 560,
);

class DevicesPanel extends StatefulWidget {
  const DevicesPanel({
    super.key,
    required this.dependencies,
    this.embedded = false,
  });
  final AppDependencies dependencies;

  /// Draw the sessions in the settings page instead of a floating panel.
  final bool embedded;

  @override
  State<DevicesPanel> createState() => _DevicesPanelState();
}

class _DevicesPanelState extends State<DevicesPanel> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<DeviceSession> _sessions = const [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await widget.dependencies.service.sessionUpdate(meta: thisDeviceMeta());
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.dependencies.service.sessionsList();
      if (!mounted) return;
      setState(() {
        _sessions = result.sessions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _revoke({String? session, bool others = false}) async {
    setState(() => _busy = true);
    try {
      await widget.dependencies.service.sessionRevoke(
        session: session,
        others: others,
      );
      final revokedSelf =
          session != null && _sessions.any((s) => s.id == session && s.current);
      if (revokedSelf) {
        await widget.dependencies.sessionController.logout();
        if (mounted) Navigator.of(context).maybePop();
        return;
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.couldnTUpdateDevices(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRevoke(DeviceSession session) async {
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.logOut,
      title: context.l10n.signOut2(session.title),
      message: context.l10n.thatDeviceWillNeedToSign,
      action: context.l10n.signOut,
      destructive: true,
    );
    if (ok) await _revoke(session: session.id);
  }

  Future<void> _confirmRevokeOthers() async {
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.monitorSmartphone,
      title: context.l10n.signOutEveryOtherDevice,
      message:
          context.l10n.thisDeviceStaysSignedInThe,
      action: context.l10n.signOutOthers,
      destructive: true,
    );
    if (ok) await _revoke(others: true);
  }

  Widget _embeddedBody() {
    final others = _sessions.where((s) => !s.current).length;
    return SettingsRefreshHook(
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) SettingsError(_error!, onRetry: _load),
          SettingsGroup(
            caption: _loading ? context.l10n.signedIn : context.l10n.signedIn2(_sessions.length),
            footer: context.l10n.eachDeviceHasItsOwnKey,
            children: _loading
                ? const [SettingsLoading()]
                : _sessions.isEmpty
                ? [
                    SettingsEmpty(
                      icon: AppIcons.monitorSmartphone,
                      title: context.l10n.noActiveSessions,
                      message:
                          context.l10n.signInOnAPhoneOr,
                    ),
                  ]
                : [
                    for (final s in _sessions)
                      _SessionTile(
                        session: s,
                        busy: _busy,
                        onSignOut: s.current ? null : () => _confirmRevoke(s),
                      ),
                  ],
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _embeddedBody();
    final scheme = Theme.of(context).colorScheme;
    final others = _sessions.where((s) => !s.current).length;
    final sessions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.sm)),
            child: Text(_error!, style: TextStyle(color: scheme.error)),
          ),
        if (!widget.embedded) ...[
          SectionLabel(context.l10n.signedIn2(_sessions.length)),
          SizedBox(height: context.space(AppSpacing.sm)),
        ],
        if (_loading)
          widget.embedded
              ? Padding(
                  padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
                  child: const Center(child: CircularProgressIndicator()),
                )
              : const SkeletonList(itemCount: 3)
        else if (_sessions.isEmpty)
          SoftCard(
            child: Text(
              context.l10n.signInOnAPhoneOr,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          )
        else
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _sessions.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _DeviceRow(
                    session: _sessions[i],
                    busy: _busy,
                    onSignOut: _sessions[i].current
                        ? null
                        : () => _confirmRevoke(_sessions[i]),
                  ),
                ],
              ],
            ),
          ),
        if (others > 0) ...[
          SizedBox(height: context.space(AppSpacing.md)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: _busy ? null : _confirmRevokeOthers,
              child: Text(context.l10n.signOutOtherDevices),
            ),
          ),
        ],
      ],
    );
    return PanelScaffold(
      header: PanelHeader(
        title: context.l10n.devices,
        subtitle:
            context.l10n.everyPlaceThisAccountIsSigned,
        icon: AppIcons.monitorSmartphone,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [sessions],
        ),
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
    final danger = AppColors.dangerOf(context);
    return QuietTile(
      icon: session.current
          ? AppIcons.smartphone
          : AppIcons.monitorSmartphone,
      label: session.title,
      subtitle: session.subtitle,
      trailing: session.current
          ? SettingsPill(context.l10n.thisDevice, color: scheme.primary)
          : TextButton(
              onPressed: busy ? null : onSignOut,
              child: Text(context.l10n.signOut, style: TextStyle(color: danger)),
            ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({required this.session, required this.busy, this.onSignOut});

  final DeviceSession session;
  final bool busy;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: context.insets(const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      )),
      leading: Icon(
        session.current ? AppIcons.smartphone : AppIcons.monitorSmartphone,
        color: scheme.primary,
      ),
      title: Text(
        session.title,
        style: TextStyle(fontWeight: context.weight(700)),
      ),
      subtitle: Text(session.subtitle),
      trailing: session.current
          ? Chip(
              label: Text(context.l10n.thisDevice),
              visualDensity: VisualDensity.compact,
              backgroundColor: scheme.primaryContainer,
              labelStyle: TextStyle(
                color: scheme.onPrimaryContainer,
                fontWeight: context.weight(600),
                fontSize: context.text.small,
              ),
              side: BorderSide.none,
            )
          : TextButton(
              onPressed: busy ? null : onSignOut,
              child: Text(context.l10n.signOut, style: TextStyle(color: scheme.error)),
            ),
    );
  }
}
