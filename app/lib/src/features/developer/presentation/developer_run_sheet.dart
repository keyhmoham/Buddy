import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../core/utils/capitalized.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/console/console_tone.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_run_status.dart';

/// One run: its steps, outputs and log, followed while it is going.
class RunSheet extends ConsumerStatefulWidget {
  const RunSheet({super.key, required this.org, required this.run, required this.onResume});
  final String org;
  final Json run;
  final void Function(String id) onResume;

  @override
  ConsumerState<RunSheet> createState() => _RunSheetState();
}

class _RunSheetState extends ConsumerState<RunSheet> {
  late Json _run = widget.run;
  late final LiveReader _reader;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _reader = LiveReader(
      ref.read(liveProvider),
      LiveInterest(const {'workflow'}, id: '${_run['id']}'),
      _read,
      unheard: const Duration(seconds: 2),
    );
    unawaited(_reader.refresh());
  }

  @override
  void dispose() {
    _reader.close();
    super.dispose();
  }

  Future<void> _read() async {
    if (!mounted || !runActive(_run['status'])) return;
    try {
      final r = await ref.read(tootiServiceProvider).developer('workflow_run_get', {
        'org': widget.org,
        'id': _run['id'],
      });
      if (mounted) setState(() => _run = r);
    } catch (_) {
      // The next change reads it again.
    }
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      final r = await ref.read(tootiServiceProvider).developer('workflow_run_cancel', {
        'org': widget.org,
        'id': _run['id'],
      });
      if (mounted) {
        setState(() => _run = {..._run, 'status': r['status'] ?? 'cancelling'});
      }
    } catch (e) {
      say(errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = '${_run['status']}';
    final report = asJsonMap(_run['report']);
    final steps = asJsonMaps(report['steps']);
    final rollback = asJsonMaps(report['rollback']);
    final events = asJsonMaps(report['events']);
    final outputs = asJsonMap(report['outputs']);
    final counts = asJsonMap(report['counts']);
    final error = '${_run['error'] ?? report['error'] ?? ''}';

    Widget group(String title, List<Json> steps) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFieldLabel(title),
        ListCard(children: [for (final s in steps) _step(context, s)]),
      ],
    );

    return AppFormFrame(
      title: '${_run['name']}',
      subtitle: [
        [
          l10n.dataLoose(capitalized(status.replaceAll('_', ' '))),
          if (_run['mode'] == 'plan') l10n.plan,
          if (_run['started_at'] != null) developerDate(_run['started_at']),
        ].join(' · '),
        if (counts.isNotEmpty)
          l10n.createdUpdatedUnchanged(
            '${counts['created'] ?? 0}',
            '${counts['updated'] ?? 0}',
            '${counts['unchanged'] ?? 0}',
          ),
      ].join('\n'),
      cancels: false,
      submit: l10n.done,
      onSubmit: () => Navigator.pop(context),
      children: [
        if (runActive(status)) const LinearProgressIndicator(),
        if (error.isNotEmpty) CopyBox(error, label: l10n.error, code: false),
        if (steps.isNotEmpty) group(l10n.steps, steps) else if (!runActive(status)) ConsoleEmpty(l10n.noStepsRan, ''),
        if (rollback.isNotEmpty) group(l10n.rolledBack, rollback),
        if (outputs.isNotEmpty) CopyBox(const JsonEncoder.withIndent('  ').convert(outputs), label: l10n.output),
        if (events.isNotEmpty)
          CopyBox(
            [
              for (final e in events)
                ['${e['level']}', if ('${e['path'] ?? ''}'.isNotEmpty) '${e['path']}', '${e['message']}'].join('  '),
            ].join('\n'),
            label: l10n.log,
          ),
        if (runActive(status))
          WideButton(
            label: _cancelling ? l10n.cancelling : l10n.cancelRun,
            quiet: true,
            danger: true,
            onPressed: _cancelling ? null : _cancel,
          ),
        if (_run['mode'] == 'run' && const {'failed', 'cancelled', 'rolled_back', 'interrupted'}.contains(status))
          WideButton(label: l10n.resume, icon: AppIcons.play, onPressed: () => widget.onResume('${_run['id']}')),
      ],
    );
  }

  Widget _step(BuildContext context, Json s) {
    final status = '${s['status']}', failed = '${s['error'] ?? ''}';
    final took = s['duration_ms'] is num ? s['duration_ms'] as num : 0;
    final about = [
      for (final k in const ['action', 'operation'])
        if ('${s[k] ?? ''}'.isNotEmpty) '${s[k]}',
      if ('${s['reason'] ?? ''}'.isNotEmpty) '${s['reason']}',
    ].join(' · ');
    return AppRow(
      title: '${s['path']}',
      titleDirection: TextDirection.ltr,
      titleLines: 2,
      leading: Icon(runIcon(status), size: context.iconSize(20), color: statusColor(context, statusTone(status))),
      time: took > 0 ? '${(took / 1000).toStringAsFixed(1)}s' : '',
      subtitle: about.isEmpty && failed.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (about.isNotEmpty) Text(about, style: AppRow.subtitleStyle(context)),
                if (failed.isNotEmpty)
                  SelectableText(failed, style: AppRow.subtitleStyle(context).copyWith(color: context.palette.danger)),
              ],
            ),
    );
  }
}
