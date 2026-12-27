import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/settings_kit.dart';
import '../data/assistant_reads.dart';
import 'assistant_common.dart';

/// Where the person reaches their assistant and what it does on its own:
/// Slack, Teams and SMS, background research and the morning brief. Accounts
/// like Google are apps: they are added and connected in Apps.
class ConnectionsPanel extends StatelessWidget {
  const ConnectionsPanel({super.key});

  static const _channelNames = {
    'telegram': 'Telegram',
    'slack': 'Slack',
    'teams': 'Microsoft Teams',
    'twilio': 'SMS',
  };

  @override
  Widget build(BuildContext context) => LoadedPanel(
    title: context.l10n.connections,
    embedded: true,
    read: connectionsProvider,
    body: (context, data, reload) => _body(
      context,
      asJsonMap(data['channels']),
      asJsonMap(asJsonMap(data['proactive'])['settings']),
      reload,
    ),
  );

  Widget _body(
    BuildContext context,
    Map<String, dynamic> channels,
    Map<String, dynamic> proactive,
    Future<void> Function() reload,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final offered = asJsonMap(channels['offered']);
    final bindings = jsonList(channels['bindings']);
    final available = _channelNames.keys
        .where((k) => offered[k] == true)
        .toList();
    String nameOf(Map<String, dynamic> b) =>
        _channelNames[b['provider']] ?? '${b['provider']}';
    final hasChannels = channels['missing'] != true;

    Future<void> saveProactive(Map<String, dynamic> change) async {
      final out =
          await runAction(context, 'proactive', 'settings_set', {
            'research': proactive['research'] == true,
            'interval_hours': proactive['interval_hours'] ?? 6,
            ...change,
          });
      if (out != null) await reload();
    }

    final hours = (proactive['interval_hours'] as num?)?.toInt() ?? 6;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsCard(
          caption: context.l10n.gmailCalendarAndOtherAccounts,
          child: Text(
            context.l10n.accountsAreAppsAddGoogleOr,
            style: TextStyle(height: 1.45, color: scheme.onSurfaceVariant),
          ),
        ),
        if (hasChannels)
          SettingsGroup(
            caption: context.l10n.telegramSlackTeamsAndSms,
            footer: bindings.isEmpty && available.isNotEmpty
                ? context.l10n.talkToYourAgentsAnswerApprovals
                : null,
            children: [
              if (available.isEmpty && bindings.isEmpty)
                SettingsEmpty(
                  icon: AppIcons.messagesSquare,
                  title: context.l10n.noChannelsOnThisNode,
                  message: context.l10n.anAdministratorAddsThemUnderAdmin,
                ),
              for (final b in bindings) ...[
                QuietSwitchTile(
                  icon: AppIcons.messagesSquare,
                  label:
                      '${nameOf(b)} · ${'${b['name'] ?? ''}'.isNotEmpty ? b['name'] : b['external']}',
                  subtitle: context.l10n.sendMeBriefsAndFinishedTasks,
                  value: b['notify'] == true,
                  onChanged: (v) async {
                    final out = await runAction(
                      context,
                      'channels',
                      'binding_set',
                      {'id': b['id'], 'notify': v},
                    );
                    if (out != null) await reload();
                  },
                ),
                QuietTile(
                  icon: AppIcons.unlink,
                  danger: true,
                  label: context.l10n.unlink2(nameOf(b)),
                  onTap: () async {
                    final out = await runAction(
                      context,
                      'channels',
                      'unlink',
                      {'id': b['id']},
                      appL10n.data('Unlinked'),
                    );
                    if (out != null) await reload();
                  },
                ),
              ],
              if (available.isNotEmpty)
                QuietTile(
                  icon: AppIcons.link,
                  label: context.l10n.linkAnAccount,
                  subtitle: available.map((k) => _channelNames[k]).join(', '),
                  onTap: () => _linkAccount(context, available, reload),
                ),
            ],
          ),
        if (proactive.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.onItsOwn,
            footer:
                '${'${proactive['last_result'] ?? ''}'.isNotEmpty ? context.l10n.lastLookResult('${proactive['last_result']}') : ''}'
                '${context.l10n.whatYourAssistantDoesAway}',
            children: [
              QuietSwitchTile(
                icon: AppIcons.sunrise,
                label: context.l10n.morningBrief,
                subtitle:
                    context.l10n.onceADayWhatNeedsYou,
                value: proactive['brief_off'] != true,
                onChanged: (v) => saveProactive({'brief_off': !v}),
              ),
              QuietSwitchTile(
                icon: AppIcons.search,
                label: context.l10n.backgroundResearch,
                subtitle: context.l10n.lookForThingsWorthDoingAnd,
                value: proactive['research'] == true,
                onChanged: (v) => saveProactive({'research': v}),
              ),
              if (proactive['research'] == true)
                SettingsChoiceRow<int>(
                  icon: AppIcons.clock,
                  label: context.l10n.lookEvery,
                  value: hours,
                  choices: [
                    AppChoice(3, context.l10n.n3Hours),
                    AppChoice(6, context.l10n.n6Hours),
                    AppChoice(12, context.l10n.n12Hours),
                    AppChoice(24, context.l10n.onceADay),
                  ],
                  onChanged: (h) => saveProactive({'interval_hours': h}),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _linkAccount(
    BuildContext context,
    List<String> available,
    Future<void> Function() reload,
  ) async {
    final out = await runAction(context, 'channels', 'link_code');
    if (out == null || !context.mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.linkAnAccount),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.sendThisToTheBuddyApp(available.map((k) => _channelNames[k]).join(', '), "${out['expires_in_minutes'] ?? 10}"),
            ),
            SizedBox(height: context.space(12)),
            SelectableText(
              '${out['send']}',
              style: TextStyle(
                fontSize: context.text.heading,
                fontWeight: context.weight(700),
                letterSpacing: 1,
              ),
            ),
            if ('${out['url'] ?? ''}'.isNotEmpty) ...[
              SizedBox(height: context.space(12)),
              Text(context.l10n.orForTelegramOpenThisLink),
              SizedBox(height: context.space(4)),
              SelectableText('${out['url']}'),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.done),
          ),
        ],
      ),
    );
    await reload();
  }
}
