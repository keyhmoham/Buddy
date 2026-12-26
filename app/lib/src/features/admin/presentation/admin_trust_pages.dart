import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../shared/app_dependencies.dart';
import '../../assistant/presentation/assistant_common.dart';
import 'admin_cards.dart';
import 'admin_channels_page.dart';
import 'admin_directory_page.dart';
import 'admin_sso_page.dart';
import 'admin_trust_parts.dart';
import 'admin_widgets.dart';

/// The admin console's host access, connection and enterprise pages. Each is
/// self-contained: it loads its own settings and saves them with the node's
/// admin actions.

Widget adminHostAccessPage(AppDependencies deps) =>
    Padded(_HostAccessAdmin(deps));

/// Connector apps: apps whose people connect an account of their own
/// (Google, through this node's OAuth client; Composio and Arcade, through
/// a connector hub). Set up here, they are listed in the Apps catalog like
/// any app, and people add and connect them from Apps.
Widget adminConnectorAppsPage(AppDependencies deps) => Padded(
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GoogleAdmin(deps),
            SizedBox(height: context.space(16)),
            BrokersAdmin(deps),
          ],
        ),
      ),
    );

Widget adminChannelsPage(AppDependencies deps) => Padded(ChannelsAdmin(deps));

Widget adminSsoPage(AppDependencies deps) => Padded(SsoAdmin(deps));

Widget adminDirectoryPage(AppDependencies deps) =>
    Padded(DirectoryAdmin(deps));

/// The node's switch for agents on people's own computers: the highest
/// access the node can give, off by default.
class _HostAccessAdmin extends AdminSettingsForm {
  const _HostAccessAdmin(super.deps);
  @override
  State<_HostAccessAdmin> createState() => _HostAccessAdminState();
}

class _HostAccessAdminState extends AdminSettingsFormState<_HostAccessAdmin> {
  @override
  Future<Map<String, dynamic>> fetch() async => asJsonMap(
        await widget.deps.service.invokeAction('hostaccess', 'admin_get'),
      );

  Future<void> _set(bool on) async {
    if (on) {
      final sure = await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: AdminText(context.l10n.letAgentsUsePeopleSOwn),
          content: AdminText(
            context.l10n.peopleCouldThenConnectTheirComputer,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: AdminText(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: AdminText(context.l10n.turnOn),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    await call(
      'hostaccess',
      'admin_set',
      {'host_enabled': on},
      on ? 'Host access on' : 'Host access off: every computer is disconnected',
    );
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final on = asJsonMap(d['settings'])['host_enabled'] == true;
    final connected = d['connected_hosts'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: context.l10n.hostAccess,
          icon: AppIcons.monitor,
          subtitle:
              context.l10n.byDefaultAgentsWorkOnlyOn,
          child: Column(
            children: [
              AppSwitchCard(
                icon: on
                    ? AppIcons.warning
                    : AppIcons.shield,
                title: context.l10n.agentsMayUsePeopleSOwn,
                subtitle: on
                    ? context.l10n.onComputersConnectedTurningItOff('$connected')
                    : context.l10n.offTheDefaultAgentsStayOn,
                value: on,
                onChanged: _set,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GoogleAdmin extends AdminSettingsForm {
  const _GoogleAdmin(super.deps);
  @override
  State<_GoogleAdmin> createState() => _GoogleAdminState();
}

class _GoogleAdminState extends AdminSettingsFormState<_GoogleAdmin> {
  final clientId = TextEditingController();
  final secret = TextEditingController();
  bool enabled = false;

  @override
  Future<Map<String, dynamic>> fetch() async {
    final out = asJsonMap(
      await widget.deps.service.invokeAction('google', 'admin_get'),
    );
    clientId.text = '${out['client_id'] ?? ''}';
    enabled = out['enabled'] == true;
    return out;
  }

  @override
  void dispose() {
    clientId.dispose();
    secret.dispose();
    super.dispose();
  }

  @override
  Widget body(Map<String, dynamic> d) => AdminSectionCard(
        title: 'Google',
        icon: AppIcons.mail,
        subtitle:
            context.l10n.peopleConnectTheirOwnGmailAnd,
        trailing: enabled
            ? const AdminStatusPill('live')
            : const AdminStatusPill('disabled'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d['fake'] == true)
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 12)),
                child: GlassSurface(
                  color: ThemeRoles.selectedFill(context),
                  borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
                  child: Padding(
                    padding: context.insets(const EdgeInsets.all(12)),
                    child: AdminText(
                      context.l10n.talkingToAFakeGoogleDecillion,
                      style: TextStyle(fontSize: context.text.label),
                    ),
                  ),
                ),
              ),
            copyable(
              context,
              context.l10n.authorizedRedirectUriAddItTo,
              '${d['redirect_uri'] ?? ''}',
            ),
            copyable(
              context,
              context.l10n.scopes,
              jsonStrings(d['scopes']).join('\n'),
            ),
            SizedBox(height: context.space(4)),
            AppSwitchCard(
              icon: AppIcons.hub,
              title: context.l10n.offerGoogleToPeople,
              subtitle: enabled
                  ? context.l10n.shownInAppsSoPeopleCan
                  : context.l10n.hiddenUntilYouTurnItOn,
              value: enabled,
              onChanged: (v) => setState(() => enabled = v),
            ),
            SizedBox(height: context.space(14)),
            adminField(clientId, context.l10n.clientId2),
            adminField(
              secret,
              context.l10n.clientSecret,
              secret: true,
              help: d['has_secret'] == true
                  ? context.l10n.savedLeaveEmptyToKeepIt
                  : null,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: () => call('google', 'admin_set', {
                  'enabled': enabled,
                  'client_id': clientId.text.trim(),
                  if (secret.text.isNotEmpty) 'client_secret': secret.text,
                }, 'Saved').then((_) => secret.clear()),
                icon: Icon(AppIcons.save, size: context.iconSize(18)),
                label: AdminText(context.l10n.saveGoogle),
              ),
            ),
          ],
        ),
      );
}

