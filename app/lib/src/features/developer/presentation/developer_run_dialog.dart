import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_spacing.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import 'developer_run_status.dart';

/// One run: its steps, outputs and log, followed while it is going.
class RunDialog extends ConsumerStatefulWidget {
  const RunDialog({super.key, 
    required this.org,
    required this.run,
    required this.onResume,
  });
  final String org;
  final Json run;
  final void Function(String id) onResume;

  @override
  ConsumerState<RunDialog> createState() => _RunDialogState();
}

class _RunDialogState extends ConsumerState<RunDialog> {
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
    if (!mounted || !active(_run['status'])) return;
    try {
      final r = await ref.read(buddyServiceProvider).developer('workflow_run_get', {'org': widget.org, 'id': _run['id']});
      if (mounted) setState(() => _run = r);
    } catch (_) {
      // The next change reads it again.
    }
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      final r = await ref.read(buddyServiceProvider).developer('workflow_run_cancel', {
        'org': widget.org,
        'id': _run['id'],
      });
      if (mounted) {
        setState(() => _run = {..._run, 'status': r['status'] ?? 'cancelling'});
      }
    } catch (e) {
      say('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = '${_run['status']}';
    final report = asJsonMap(_run['report']);
    final steps = asJsonMaps(report['steps']);
    final rollback = asJsonMaps(report['rollback']);
    final events = asJsonMaps(report['events']);
    final outputs = asJsonMap(report['outputs']);
    final counts = asJsonMap(report['counts']);
    final error = '${_run['error'] ?? report['error'] ?? ''}';

    Widget stepTile(Json s) {
      final st = '${s['status']}';
      final op = '${s['operation'] ?? ''}';
      final err = '${s['error'] ?? ''}';
      return Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 3)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(statusIcon(st), size: context.iconSize(18), color: statusColor(context, st)),
            SizedBox(width: context.space(AppSpacing.xs)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${s['path']}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: context.weight(600),
                          ),
                        ),
                        TextSpan(
                          text:
                              '  ${s['action'] ?? s['kind'] ?? ''}${op.isEmpty ? '' : ' · $op'}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    style: TextStyle(fontSize: context.text.label),
                  ),
                  if ('${s['reason'] ?? ''}'.isNotEmpty)
                    Text(
                      '${s['reason']}',
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (err.isNotEmpty)
                    SelectableText(
                      err,
                      style: TextStyle(fontSize: context.text.label, color: scheme.error),
                    ),
                ],
              ),
            ),
            if (s['duration_ms'] is num && (s['duration_ms'] as num) > 0)
              Text(
                '${((s['duration_ms'] as num) / 1000).toStringAsFixed(1)}s',
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
          ],
        ),
      );
    }

    return AlertDialog(
      title: Row(
        children: [
          Icon(statusIcon(status), color: statusColor(context, status)),
          SizedBox(width: context.space(AppSpacing.sm)),
          Expanded(child: Text('${_run['name']} · $status')),
          if (active(status))
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      content: SizedBox(
        width: 760,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              '${_run['mode'] == 'plan' ? 'Plan' : 'Run'} ${_run['id']} · started ${developerDate(_run['started_at'])}'
              '${counts.isEmpty ? '' : ' · ${counts['created'] ?? 0} created, ${counts['updated'] ?? 0} updated, ${counts['unchanged'] ?? 0} unchanged'}',
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
            if (error.isNotEmpty) ...[
              SizedBox(height: context.space(AppSpacing.sm)),
              SelectableText(error, style: TextStyle(color: scheme.error)),
            ],
            SizedBox(height: context.space(AppSpacing.sm)),
            Text('Steps', style: Theme.of(context).textTheme.titleSmall),
            if (steps.isEmpty)
              empty(context, active(status) ? 'Starting…' : 'No steps ran.'),
            for (final s in steps) stepTile(s),
            if (rollback.isNotEmpty) ...[
              SizedBox(height: context.space(AppSpacing.sm)),
              Text(
                'Rolled back',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final s in rollback) stepTile(s),
            ],
            if (outputs.isNotEmpty) ...[
              SizedBox(height: context.space(AppSpacing.sm)),
              Text('Outputs', style: Theme.of(context).textTheme.titleSmall),
              SizedBox(height: context.space(4)),
              SelectableText(
                const JsonEncoder.withIndent('  ').convert(outputs),
                style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label),
              ),
            ],
            if (events.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Log (${events.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                children: [
                  for (final e in events)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SelectableText(
                        '${e['level']}  ${'${e['path'] ?? ''}'.isEmpty ? '' : '${e['path']}  '}${e['message']}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: context.text.small,
                          color: e['level'] == 'error'
                              ? scheme.error
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        if (active(status))
          TextButton(
            onPressed: _cancelling ? null : _cancel,
            child: Text(_cancelling ? 'Cancelling…' : 'Cancel run'),
          ),
        if (_run['mode'] == 'run' &&
            const {
              'failed',
              'cancelled',
              'rolled_back',
              'interrupted',
            }.contains(status))
          TextButton(
            onPressed: () => widget.onResume('${_run['id']}'),
            child: const Text('Resume'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
