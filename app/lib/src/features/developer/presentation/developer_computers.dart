import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../data/developer_reads.dart';
import 'developer_parts.dart';

class Computers extends DeveloperPage {
  const Computers({super.key, required super.org});
  @override
  ConsumerState<Computers> createState() => _ComputersState();
}

class _ComputersState extends DeveloperPageState<Computers> {
  @override
  DeveloperRead get read => developerComputersProvider(widget.org);

  Future<void> _create() async {
    final input = await showAppDialog<Json>(
      context: context,
      builder: (_) => _ComputerDialog(options: asJsonMap(data['options'])),
    );
    if (input == null) return;
    await change(() => call('computer_create', {'input': input}));
  }

  Future<void> _exec(Json c) async {
    final command = await ask(
      context,
      context.l10n.runOn("${c['name']}"),
      context.l10n.command,
      hint: context.l10n.lsLaWorkspace,
      action: context.l10n.run,
    );
    if (command == null || command.trim().isEmpty) return;
    try {
      final r = await call('computer_exec', {'id': c['id'], 'command': command});
      if (!mounted) return;
      await showAppDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.exitMs("${r['exitCode']}", "${r['ms']}")),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: SelectableText(
                '${r['stdout'] ?? ''}${'${r['stderr'] ?? ''}'.isEmpty ? '' : '\n--- stderr ---\n${r['stderr']}'}',
                style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.close))],
        ),
      );
    } catch (e) {
      say('$e');
    }
  }

  @override
  Widget content(BuildContext context) {
    final list = asJsonMaps(data['list']);
    final options = asJsonMap(data['options']);
    return ListView(
      padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
      children: [
        DeveloperCard(
          title: context.l10n.computers,
          trailing: FilledButton.icon(
            onPressed: _create,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: Text(context.l10n.newComputer),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.linuxMachinesYourCodeDrivesThrough("${options['idleStopMin'] ?? 30}"),
                style: TextStyle(fontSize: context.text.small, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              SizedBox(height: context.space(8)),
              if (list.isEmpty) empty(context, context.l10n.noComputersYet),
              for (final c in list)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(c['status'] == 'running' ? AppIcons.monitor : AppIcons.monitorOff),
                  title: Text('${c['name']}'),
                  subtitle: Text(
                    context.l10n.vcpuGbMin(
                      "${c['status']}",
                      compactDecimal(asJsonNum(asJsonMap(c['spec'])['cpu'])),
                      (asJsonNum(asJsonMap(c['spec'])['memoryMb']) / 1024).toStringAsFixed(1),
                      "${c['image']}",
                      compactDecimal(asJsonNum(c['minutes']), decimals: 1),
                    ),
                  ),
                  trailing: Wrap(
                    children: [
                      if (c['status'] == 'running')
                        IconButton(
                          tooltip: context.l10n.runACommand,
                          onPressed: () => _exec(c),
                          icon: const Icon(AppIcons.terminal),
                        ),
                      IconButton(
                        tooltip: c['status'] == 'running' ? context.l10n.stop : context.l10n.start,
                        onPressed: () => change(
                          () => call('computer_status', {
                            'id': c['id'],
                            'status': c['status'] == 'running' ? 'stopped' : 'running',
                          }),
                        ),
                        icon: Icon(c['status'] == 'running' ? AppIcons.circleStop : AppIcons.circlePlay),
                      ),
                      IconButton(
                        tooltip: context.l10n.delete2,
                        onPressed: () async {
                          if (await confirm(
                            context,
                            context.l10n.delete("${c['name']}"),
                            context.l10n.theComputerAndItsFilesAre,
                            action: context.l10n.delete2,
                          )) {
                            await change(() => call('computer_delete', {'id': c['id']}));
                          }
                        },
                        icon: const Icon(AppIcons.trash2),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ComputerDialog extends StatefulWidget {
  const _ComputerDialog({required this.options});
  final Json options;
  @override
  State<_ComputerDialog> createState() => _ComputerDialogState();
}

class _ComputerDialogState extends State<_ComputerDialog> {
  final name = TextEditingController();
  late final images = asJsonMaps(widget.options['images']);
  late String image = images.isEmpty ? '' : '${images.first['id']}';
  late double cpu = asJsonNum(asJsonMap(widget.options['cpu'])['default']).clamp(.25, 64).toDouble();
  late double memory = asJsonNum(asJsonMap(widget.options['memoryMb'])['default']).clamp(512, 1 << 20).toDouble();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cpuRange = asJsonMap(widget.options['cpu']);
    final memRange = asJsonMap(widget.options['memoryMb']);
    final maxCpu = asJsonNum(cpuRange['max']) < .25 ? .25 : asJsonNum(cpuRange['max']);
    final maxMem = asJsonNum(memRange['max']) < 512 ? 512.0 : asJsonNum(memRange['max']);
    return AlertDialog(
      title: Text(context.l10n.newComputer),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: context.l10n.name, border: const OutlineInputBorder()),
              ),
              if (images.length > 1) ...[
                SizedBox(height: context.space(14)),
                AppChoiceField<String>(
                  label: context.l10n.image,
                  value: image,
                  onChanged: (v) => setState(() => image = v),
                  choices: [
                    for (final i in images) AppChoice('${i['id']}', '${i['name']}', hint: '${i['description'] ?? ''}'),
                  ],
                ),
              ],
              SizedBox(height: context.space(14)),
              Text('${compactDecimal(cpu)} vCPU'),
              Slider(
                value: cpu.clamp(.25, maxCpu),
                min: .25,
                max: maxCpu,
                divisions: ((maxCpu - .25) / .25).round().clamp(1, 256),
                onChanged: (v) => setState(() => cpu = v),
              ),
              Text(context.l10n.gbMemory((memory / 1024).toStringAsFixed(2))),
              Slider(
                value: memory.clamp(512, maxMem),
                min: 512,
                max: maxMem,
                divisions: ((maxMem - 512) / 256).round().clamp(1, 512),
                onChanged: (v) => setState(() => memory = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'name': name.text.trim(),
            'image': image,
            'spec': {'cpu': cpu, 'memoryMb': memory.round()},
          }),
          child: Text(context.l10n.createAndStart),
        ),
      ],
    );
  }
}
