import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import '../data/admin_reads.dart';
import 'admin_cards.dart';
import 'admin_trust_parts.dart';
import 'admin_widgets.dart';

class ChannelsAdmin extends AdminSettingsForm {
  const ChannelsAdmin({super.key});
  @override
  ConsumerState<ChannelsAdmin> createState() => _ChannelsAdminState();
}

class _ChannelsAdminState extends AdminSettingsFormState<ChannelsAdmin> {
  // Per provider: which fields it takes, with their labels.
  static const _providers = {
    'slack': (
      'Slack',
      AppIcons.hash,
      [
        ('app_id', 'App ID', false, null),
        ('secret', 'Signing secret', true, null),
        ('token', 'Bot token (xoxb-…)', true, null),
      ],
    ),
    'teams': (
      'Microsoft Teams',
      AppIcons.usersRound,
      [
        ('app_id', 'Bot app ID', false, null),
        ('tenant', 'Tenant ID', false, 'Empty for any tenant'),
        ('secret', 'App password', true, null),
      ],
    ),
    'twilio': (
      'SMS (Twilio)',
      AppIcons.chat,
      [
        ('app_id', 'Account SID', false, null),
        ('from', 'From number (+1…)', false, null),
        ('token', 'Auth token', true, null),
      ],
    ),
  };

  final controllers = <String, TextEditingController>{};
  final enabled = <String, bool>{};

  TextEditingController _c(String provider, String field) =>
      controllers.putIfAbsent('$provider.$field', TextEditingController.new);

  @override
  FutureProvider<Map<String, dynamic>> get read =>
      adminReadProvider((namespace: 'channels', action: 'admin_get'));

  @override
  void fill(Map<String, dynamic> data) {
    for (final p in _providers.keys) {
      final st = asJsonMap(data[p]);
      enabled[p] = st['enabled'] == true;
      for (final f in const ['app_id', 'from', 'tenant']) {
        _c(p, f).text = '${st[f] ?? ''}';
      }
    }
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final endpoints = asJsonMap(d['endpoints']);
    final base = ref.read(buddyServiceProvider).client.baseUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminText(
          context.l10n.peopleLinkTheirTelegramSlackTeams,
          style: TextStyle(
            fontSize: context.text.label,
            height: 1.35,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: context.space(16)),
        AdminSectionCard(
          title: 'Telegram',
          icon: AppIcons.send,
          trailing: asJsonMap(d['telegram'])['enabled'] == true
              ? const AdminStatusPill('live')
              : const AdminStatusPill('disabled'),
          child: AdminText(
            asJsonMap(d['telegram'])['enabled'] == true
                ? context.l10n.theBotIsSetUpIn("${asJsonMap(d['telegram'])['app_id']}")
                : context.l10n.setDecillionTelegramBotTokenDecillion,
          ),
        ),
        SizedBox(height: context.space(12)),
        for (final p in _providers.entries) ...[
          AdminSectionCard(
            title: p.value.$1,
            icon: p.value.$2,
            trailing: (enabled[p.key] ?? false)
                ? const AdminStatusPill('live')
                : const AdminStatusPill('disabled'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSwitchCard(
                  icon: p.value.$2,
                  title: context.l10n.onLabel,
                  subtitle: (enabled[p.key] ?? false)
                      ? context.l10n.peopleCanLinkThisChannel
                      : context.l10n.notOfferedUntilYouTurnIt,
                  value: enabled[p.key] ?? false,
                  onChanged: (v) => setState(() => enabled[p.key] = v),
                ),
                SizedBox(height: context.space(14)),
                for (final f in p.value.$3)
                  adminField(
                    _c(p.key, f.$1),
                    f.$2,
                    secret: f.$3,
                    help: f.$3 &&
                            (asJsonMap(d[p.key])[f.$1 == 'secret'
                                    ? 'has_secret'
                                    : 'has_token'] ==
                                true)
                        ? context.l10n.savedLeaveEmptyToKeepIt
                        : f.$4,
                  ),
                if (p.key == 'slack') ...[
                  copyable(
                    context,
                    context.l10n.eventSubscriptionsUrl,
                    '$base${endpoints['slack'] ?? ''}',
                  ),
                  copyable(
                    context,
                    context.l10n.interactivityUrl,
                    '$base${endpoints['slack_actions'] ?? ''}',
                  ),
                ] else
                  copyable(
                    context,
                    p.key == 'teams'
                        ? context.l10n.messagingEndpoint
                        : context.l10n.incomingMessageWebhook,
                    '$base${endpoints[p.key] ?? ''}',
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    onPressed: () {
                      final body = <String, dynamic>{
                        'provider': p.key,
                        'enabled': enabled[p.key] ?? false,
                      };
                      for (final f in p.value.$3) {
                        final v = _c(p.key, f.$1).text.trim();
                        if (!f.$3 || v.isNotEmpty) body[f.$1] = v;
                      }
                      call('channels', 'admin_set', body, 'Saved').then((_) {
                        for (final f in p.value.$3.where((f) => f.$3)) {
                          _c(p.key, f.$1).clear();
                        }
                      });
                    },
                    icon: Icon(AppIcons.save, size: context.iconSize(18)),
                    label: AdminText(context.l10n.save2(p.value.$1)),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.space(16)),
        ],
      ],
    );
  }
}

/// Hubs that bring many apps at once. No node offers them yet.
class BrokersAdmin extends StatelessWidget {
  const BrokersAdmin({super.key});

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: context.l10n.composioAndArcade,
    icon: AppIcons.puzzle,
    subtitle: context.l10n.connectorHubsBringHundredsOfApps,
    child: AdminEmptyState(
      context.l10n.noConnectorHubs,
      context.l10n.presetsFromTheNodeAppearHere,
      icon: AppIcons.puzzle,
    ),
  );
}
