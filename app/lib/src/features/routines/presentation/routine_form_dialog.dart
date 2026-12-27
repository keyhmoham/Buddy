import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_time_fields.dart';
import '../../../domain/models/bot.dart';
import 'routine_time_text.dart';

class RoutineFormDialog extends ConsumerStatefulWidget {
  const RoutineFormDialog({super.key, this.existing, required this.space});
  final Map<String, dynamic>? existing;
  final String space;

  @override
  ConsumerState<RoutineFormDialog> createState() => _RoutineFormDialogState();
}

class _RoutineFormDialogState extends ConsumerState<RoutineFormDialog> {
  late final name =
      TextEditingController(text: widget.existing?['name'] as String? ?? '');
  late final task =
      TextEditingController(text: widget.existing?['task'] as String? ?? '');
  late int delay = (widget.existing?['delay_sec'] as num?)?.toInt() ?? 300;
  late int interval =
      (widget.existing?['interval_sec'] as num?)?.toInt() ?? 3600;
  late String target = widget.existing?['target'] as String? ?? '';
  late String type = widget.existing?['type'] as String? ?? 'delayed';

  @override
  void initState() {
    super.initState();
    task.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    task.removeListener(_changed);
    name.dispose();
    task.dispose();
    super.dispose();
  }

  String get _preview => type == 'periodic'
      ? 'every ${fmtDur(interval)}'
      : context.l10n.onceFromNow(fmtDur(delay));

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final agents = [
      for (final bot in ref.watch(spaceBotsProvider(widget.space)).value ?? const <Bot>[])
        if (bot.kind == 'agent') bot,
    ];
    final known = agents.any((a) => a.id == target);
    return AppFormFrame(
      icon: editing ? AppIcons.calendarCog : AppIcons.alarmClockPlus,
      title: editing ? context.l10n.editRoutine : context.l10n.newRoutine,
      subtitle: context.l10n.aTaskThatRunsByItself,
      submit: editing ? context.l10n.save : context.l10n.createRoutine,
      onSubmit: task.text.trim().isEmpty
          ? null
          : () => Navigator.pop(context, {
                'name': name.text.trim(),
                'type': type,
                'target': target,
                'task': task.text.trim(),
                'delay_sec': type == 'delayed' ? delay : 0,
                'interval_sec': type == 'periodic' ? interval : 0,
              }),
      children: [
        TextField(
            controller: name,
            decoration: InputDecoration(
              labelText: context.l10n.name,
              hintText: context.l10n.eGMorningScan,
              prefixIcon: const Icon(AppIcons.pencilLine),
            )),
        AppSegmentedField<String>(
          label: context.l10n.when,
          value: type,
          onChanged: editing ? (_) {} : (v) => setState(() => type = v),
          choices: [
            AppChoice('delayed', context.l10n.once,
                icon: AppIcons.timer,
                hint: context.l10n.runsASingleTimeAfterThe),
            AppChoice('periodic', context.l10n.repeating,
                icon: AppIcons.repeat,
                hint: context.l10n.runsAgainAndAgainOnA),
          ],
        ),
        if (type == 'delayed')
          AppDurationField(
              label: context.l10n.runAfter,
              seconds: delay,
              presets: const [60, 300, 900, 3600, 21600, 86400],
              onChanged: (v) => setState(() => delay = v))
        else
          AppDurationField(
              label: context.l10n.runEvery,
              seconds: interval,
              presets: const [300, 900, 3600, 21600, 86400, 604800],
              onChanged: (v) => setState(() => interval = v)),
        AppChoiceField<String>(
          label: context.l10n.whoDoesIt,
          hint: target.isEmpty
              ? context.l10n.theRoutineRunsTheTaskItself
              : context.l10n.theTaskIsHandedToThis,
          value: target,
          onChanged: (v) => setState(() => target = v),
          choices: [
            AppChoice('', context.l10n.runInline, icon: AppIcons.zap),
            for (final a in agents)
              AppChoice(a.id, a.name.isEmpty ? a.id : a.name,
                  icon: AppIcons.bot),
            if (target.isNotEmpty && !known)
              AppChoice(target, context.l10n.currentAgent,
                  icon: AppIcons.bot),
          ],
        ),
        TextField(
            controller: task,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: context.l10n.task,
              hintText: context.l10n.whatShouldTheRoutineDo,
              alignLabelWithHint: true,
            )),
        Container(
          width: double.infinity,
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
          decoration: ShapeDecoration(
            color: ThemeRoles.wellFill(context),
            shape: context.style.shape(AppShape.controlOf(context)),
          ),
          child: Row(children: [
            Icon(AppIcons.clock,
                size: context.iconSize(18), color: ThemeRoles.wellInk(context)),
            SizedBox(width: context.space(10)),
            Expanded(
              child: Text(context.l10n.runs(_preview),
                  style: TextStyle(
                      fontWeight: context.weight(700),
                      color: ThemeRoles.wellInk(context))),
            ),
          ]),
        ),
      ],
    );
  }
}
