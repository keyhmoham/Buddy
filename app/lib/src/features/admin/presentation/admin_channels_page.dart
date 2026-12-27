import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../assistant/presentation/assistant_common.dart';
import 'admin_cards.dart';
import 'admin_trust_parts.dart';
import 'admin_widgets.dart';

class ChannelsAdmin extends AdminSettingsForm {
  const ChannelsAdmin({super.key});
  @override
  State<ChannelsAdmin> createState() => _ChannelsAdminState();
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
  Future<Map<String, dynamic>> fetch() async {
    final out = asJsonMap(
      await context.read(buddyServiceProvider).invokeAction('channels', 'admin_get'),
    );
    for (final p in _providers.keys) {
      final st = asJsonMap(out[p]);
      enabled[p] = st['enabled'] == true;
      for (final f in const ['app_id', 'from', 'tenant']) {
        _c(p, f).text = '${st[f] ?? ''}';
      }
    }
    return out;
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
    final base = context.read(buddyServiceProvider).client.baseUrl;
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

class BrokersAdmin extends AdminSettingsForm {
  const BrokersAdmin({super.key});
  @override
  State<BrokersAdmin> createState() => _BrokersAdminState();
}

class _BrokersAdminState extends AdminSettingsFormState<BrokersAdmin> {
  @override
  /// Expo has no tools.broker_presets / broker_add.
  Future<Map<String, dynamic>> fetch() async => const {'brokers': <dynamic>[]};

  Future<void> _add(Map<String, dynamic> b) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: AdminText(context.l10n.connectorHubsAreNotOnThis),
    ));
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final brokers = jsonList(d['brokers']);
    return AdminSectionCard(
      title: context.l10n.composioAndArcade,
      icon: AppIcons.puzzle,
      subtitle:
          context.l10n.connectorHubsBringHundredsOfApps,
      child: brokers.isEmpty
          ? AdminEmptyState(
              context.l10n.noConnectorHubs,
              context.l10n.presetsFromTheNodeAppearHere,
              icon: AppIcons.puzzle,
            )
          : Column(
              children: [
                for (final b in brokers)
                  Padding(
                    padding: context.insets(const EdgeInsets.only(bottom: 10)),
                    child: GlassSurface(
                      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
                      child: Padding(
                        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 14)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: ShapeDecoration(
                                color: ThemeRoles.wellFill(context),
                                shape: context.style.shape(context.corner(16)),
                              ),
                              child: Icon(
                                AppIcons.hub,
                                color: ThemeRoles.selectedInk(context),
                              ),
                            ),
                            SizedBox(width: context.space(12)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AdminText(
                                    '${b['name']}',
                                    style: TextStyle(
                                      fontWeight: context.weight(700),
                                      fontSize: context.text.body,
                                    ),
                                  ),
                                  SizedBox(height: context.space(2)),
                                  AdminText(
                                    '${b['site']}',
                                    style: TextStyle(
                                      fontSize: context.text.small,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontWeight: context.weight(600),
                                    ),
                                  ),
                                  SizedBox(height: context.space(6)),
                                  AdminText(
                                    '${b['description']}',
                                    style: TextStyle(
                                      fontSize: context.text.label,
                                      height: 1.35,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                  if ('${b['docs'] ?? ''}'.isNotEmpty) ...[
                                    SizedBox(height: context.space(4)),
                                    AdminText(
                                      'Docs: ${b['docs']}',
                                      style: TextStyle(
                                        fontSize: context.text.small,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            SizedBox(width: context.space(8)),
                            FilledButton.tonal(
                              onPressed: () => _add(b),
                              child: AdminText(context.l10n.add2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
