import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import 'admin_ai_pages.dart';
import 'admin_cards.dart';
import 'admin_page_host.dart';
import 'admin_widgets.dart';

Widget voicePage(AdminPageHostState host) {
  final setting = asJsonMap(host.widget.results['llm.llm_voice_get']);
  final roles = asJsonMap(setting['roles']);
  final providers = asJsonMaps(setting['providers']);
  return ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionCard(
          title: host.context.l10n.liveVoice,
          icon: AppIcons.speech,
          subtitle: host.context.l10n.powersTalkOnTheHomeDecillion,
          child: AdminText(
            providers.isEmpty
                ? host.context.l10n.noEnabledLlmProviderWithAn
                : host.context.l10n.eachRoleNeedsAModelMarked,
            style: Theme.of(host.context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(host.context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        SizedBox(height: host.context.space(16)),
        voiceRoleCard(
          host,
          role: 'transcription',
          title: host.context.l10n.transcriptionStt,
          icon: AppIcons.mic,
          subtitle: host.context.l10n.turnsThePersonSSpokenAudio,
          roles: roles,
          providers: providers,
          showVoiceName: false,
        ),
        SizedBox(height: host.context.space(16)),
        voiceRoleCard(
          host,
          role: 'speech',
          title: host.context.l10n.speechTts,
          icon: AppIcons.volume2,
          subtitle: host.context.l10n.speaksBuddySReplyAloudMark,
          roles: roles,
          providers: providers,
          showVoiceName: true,
        ),
        SizedBox(height: host.context.space(16)),
        voiceRoleCard(
          host,
          role: 'live',
          title: host.context.l10n.liveRealtime,
          icon: AppIcons.waves,
          subtitle: host.context.l10n.optionalEndToEndRealtimeModel,
          roles: roles,
          providers: providers,
          showVoiceName: true,
        ),
      ],
    ),
  );
}

Widget voiceRoleCard(
  AdminPageHostState host, {
  required String role,
  required String title,
  required IconData icon,
  required String subtitle,
  required Map<String, dynamic> roles,
  required List<Map<String, dynamic>> providers,
  required bool showVoiceName,
}) {
  final r = asJsonMap(roles[role]);
  final enabled = r['enabled'] == true;
  final active = r['active'] == true;
  final providerId = '${r['provider_id'] ?? ''}';
  final modelId = '${r['model_id'] ?? ''}';
  final voice = '${r['voice'] ?? ''}';
  final status = '${r['status'] ?? ''}';
  Map<String, dynamic> body({
    bool? on,
    String? provider,
    String? model,
    String? voiceName,
  }) => {
    'role': role,
    'enabled': on ?? enabled,
    'provider_id': provider ?? providerId,
    'model_id': model ?? modelId,
    'voice': voiceName ?? voice,
  };
  List<Map<String, dynamic>> roleModels(String id) {
    final p = providers.cast<Map<String, dynamic>?>().firstWhere(
      (x) => '${x?['id']}' == id,
      orElse: () => null,
    );
    final byRole = asJsonMap(p?['models']);
    return asJsonMaps(byRole[role]);
  }

  return AdminSectionCard(
    title: title,
    icon: icon,
    subtitle: subtitle,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status.isNotEmpty) ...[
          AdminText(
            status,
            style: Theme.of(host.context).textTheme.bodySmall?.copyWith(
              color: active
                  ? Theme.of(host.context).colorScheme.primary
                  : Theme.of(host.context).colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: host.context.space(12)),
        ],
        AppSwitchCard(
          icon: icon,
          title: enabled
              ? (active ? 'On' : 'On, but unusable')
              : host.context.l10n.off,
          subtitle: enabled
              ? (active
                    ? 'This role uses the model below.'
                    : 'Enabled, but the model is missing or misconfigured — check Providers and Models.')
              : modelId.isEmpty
              ? host.context.l10n.pickAProviderAndModelBelow3
              : host.context.l10n.roleIsOffTalkWillNot,
          value: enabled,
          onChanged: modelId.isEmpty && !enabled
              ? null
              : (value) => host.widget.onDirectAction(
                  'llm',
                  'llm_voice_set',
                  body(on: value),
                ),
        ),
        SizedBox(height: host.context.space(20)),
        modelPicker(
          host,
          slot: 'voice-$role',
          providers: providers,
          providerId: providerId,
          modelId: modelId,
          modelsOf: roleModels,
          onSelect: (provider, model) => host.widget.onDirectAction(
            'llm',
            'llm_voice_set',
            body(on: true, provider: provider, model: model),
          ),
        ),
        if (showVoiceName) ...[
          SizedBox(height: host.context.space(18)),
          TextFormField(
            key: ValueKey('voice-name-$role-$voice'),
            initialValue: voice,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: host.context.l10n.voiceNameOptional,
              hintText: host.context.l10n.afHeartAlloyPuck,
              border: const OutlineInputBorder(),
              helperText: host.context.l10n.pressEnterToSaveLeaveBlank,
            ),
            onFieldSubmitted: (value) => host.widget.onDirectAction(
              'llm',
              'llm_voice_set',
              body(voiceName: value.trim()),
            ),
          ),
        ],
      ],
    ),
  );
}
