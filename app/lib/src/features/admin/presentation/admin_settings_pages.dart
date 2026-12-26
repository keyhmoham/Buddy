import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import 'admin_machine_editor.dart';
import 'admin_model_editors.dart';
import 'admin_prompt_editor.dart';
import 'admin_widgets.dart';

import 'admin_page_host.dart';

Widget pricingPage(AdminPageHostState host) => PricingEditor(
  key: ValueKey(
    jsonEncode(asJsonMap(host.widget.results['settings.get'])['pricing']),
  ),
  settings: asJsonMap(host.widget.results['settings.get']),
  onSave: (pricing) =>
      host.widget.onDirectAction('settings', 'update', {'pricing': pricing}),
  onModels: () => host.widget.onNavigate(host.context.l10n.models),
);

Widget machinePage(AdminPageHostState host) => MachineEditor(
  key: ValueKey(
    jsonEncode(asJsonMap(host.widget.results['settings.get'])['machine']),
  ),
  settings: asJsonMap(host.widget.results['settings.get']),
  onSave: (machine) =>
      host.widget.onDirectAction('settings', 'update', {'machine': machine}),
);

/// The engine the node's agents run on (settings.agentic_engine): deep
/// agents (the default) or DeepSeek Harness. Agents move on their next turn.
Widget agenticEnginePage(AdminPageHostState host) {
  final current =
      '${asJsonMap(host.widget.results['settings.get'])['agentic_engine'] ?? 'deepagents'}';
  const engines = {'deepagents': 'Deep agents', 'harness': 'DeepSeek Harness'};
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AdminText(host.context.l10n.whatEveryAgentOnThisNode),
      SizedBox(height: host.context.space(16)),
      Wrap(
        spacing: host.context.space(8),
        runSpacing: host.context.space(8),
        children: [
          for (final e in engines.entries)
            ChoiceChip(
              label: AdminText(e.value),
              selected: e.key == current,
              onSelected: (_) {
                if (e.key != current) {
                  host.widget.onDirectAction('settings', 'update', {
                    'agentic_engine': e.key,
                  });
                }
              },
            ),
        ],
      ),
    ],
  );
}

Widget agentInstructionsPage(AdminPageHostState host) => PromptEditor(
  key: ValueKey(
    asJsonMap(host.widget.results['settings.get'])['universal_system_prompt'],
  ),
  value:
      '${asJsonMap(host.widget.results['settings.get'])['universal_system_prompt'] ?? ''}',
  onSave: (value) => host.widget.onDirectAction('settings', 'update', {
    'universal_system_prompt': value,
  }),
);
