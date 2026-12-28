import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_rows.dart';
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
    final input = await showAppForm<Json>(context, _ComputerForm(options: asJsonMap(data['options'])), maxWidth: 460);
    if (input == null) return;
    await change(() => call('computer_create', {'input': input}));
  }

  Future<void> _exec(Json c) async {
    final command = await askText(
      context,
      title: context.l10n.runOn("${c['name']}"),
      label: context.l10n.command,
      hint: context.l10n.lsLaWorkspace,
      action: context.l10n.run,
    );
    if (command == null) return;
    try {
      final r = await call('computer_exec', {'id': c['id'], 'command': command});
      if (!mounted) return;
      final err = '${r['stderr'] ?? ''}';
      await showNote(
        context,
        title: context.l10n.exitMs("${r['exitCode']}", "${r['ms']}"),
        maxWidth: 680,
        children: [
          if (err.isNotEmpty) CopyBox(err, label: context.l10n.errors),
          CopyBox('${r['stdout'] ?? ''}', label: err.isEmpty ? '' : context.l10n.output),
        ],
      );
    } catch (e) {
      say(errorText(e));
    }
  }

  Future<void> _delete(Json c) async {
    if (await askFirst(
      context,
      title: context.l10n.delete("${c['name']}"),
      text: context.l10n.theComputerAndItsFilesAre,
      action: context.l10n.delete2,
      danger: true,
    )) {
      await change(() => call('computer_delete', {'id': c['id']}));
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final options = asJsonMap(data['options']);
    return [
      ConsoleList(
        title: l10n.developerYourComputers,
        subtitle: l10n.linuxMachinesYourCodeDrivesThrough("${options['idleStopMin'] ?? 30}"),
        trailing: PageActions([PageAction(l10n.newComputer, AppIcons.plus, _create, main: true)]),
        empty: l10n.noComputersYet,
        emptyIcon: AppIcons.monitor,
        rows: [for (final c in asJsonMaps(data['list'])) _row(context, c)],
      ),
    ];
  }

  Widget _row(BuildContext context, Json c) {
    final l10n = context.l10n;
    final on = c['status'] == 'running';
    final spec = asJsonMap(c['spec']);
    return ConsoleRow(
      leading: IconTile(on ? AppIcons.monitor : AppIcons.monitorOff),
      title: '${c['name']}',
      status: '${c['status']}',
      subtitle: l10n.vcpuGbMin(
        compactDecimal(asJsonNum(spec['cpu'])),
        (asJsonNum(spec['memoryMb']) / 1024).toStringAsFixed(1),
        '${c['image']}',
        compactDecimal(asJsonNum(c['minutes']), decimals: 1),
      ),
      actions: [
        if (on) RowAction(l10n.runACommand, AppIcons.terminal, () => _exec(c)),
        RowAction(
          on ? l10n.stop : l10n.start,
          on ? AppIcons.circleStop : AppIcons.circlePlay,
          () => change(() => call('computer_status', {'id': c['id'], 'status': on ? 'stopped' : 'running'})),
        ),
        RowAction(l10n.delete2, AppIcons.trash2, () => _delete(c), danger: true),
      ],
    );
  }
}

class _ComputerForm extends StatefulWidget {
  const _ComputerForm({required this.options});
  final Json options;
  @override
  State<_ComputerForm> createState() => _ComputerFormState();
}

class _ComputerFormState extends State<_ComputerForm> {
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
    Widget amount(
      String label,
      String value,
      double v,
      double least,
      double most,
      double step,
      ValueChanged<double> to,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFieldLabel(label, trailing: Text(value, style: AppRow.titleStyle(context))),
        Slider(
          value: v.clamp(least, most),
          min: least,
          max: most,
          divisions: ((most - least) / step).round().clamp(1, 512),
          label: value,
          onChanged: (v) => setState(() => to(v)),
        ),
      ],
    );
    return AppFormFrame(
      title: context.l10n.newComputer,
      submit: context.l10n.createAndStart,
      onSubmit: () => Navigator.pop(context, {
        'name': name.text.trim(),
        'image': image,
        'spec': {'cpu': cpu, 'memoryMb': memory.round()},
      }),
      children: [
        AppTextField(controller: name, label: context.l10n.name),
        if (images.length > 1)
          AppChoiceList<String>(
            value: image,
            onChanged: (v) => setState(() => image = v),
            choices: [
              for (final i in images)
                AppChoice('${i['id']}', '${i['name']}', hint: '${i['description'] ?? ''}', icon: AppIcons.package),
            ],
          ),
        amount(context.l10n.cpu, '${compactDecimal(cpu)} vCPU', cpu, .25, maxCpu, .25, (v) => cpu = v),
        amount(
          context.l10n.memory,
          context.l10n.gbMemory((memory / 1024).toStringAsFixed(2)),
          memory,
          512,
          maxMem,
          256,
          (v) => memory = v,
        ),
      ],
    );
  }
}
