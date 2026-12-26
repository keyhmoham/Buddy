import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_spacing.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import 'developer_run_status.dart';

/// One run: its steps, outputs and log, followed while it is going.
class RunDialog extends StatefulWidget {
  const RunDialog({
    required this.service,
    required this.org,
    required this.run,
    required this.onResume,
  });
  final BuddyService service;
  final String org;
  final Json run;
  final void Function(String id) onResume;

  @override
  State<RunDialog> createState() => _RunDialogState();
}

class _RunDialogState extends State<RunDialog> {
  late Json _run = widget.run;
  Timer? _poll;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _follow() {
    _poll?.cancel();
    if (!active(_run['status'])) return;
    _poll = Timer(const Duration(seconds: 2), () async {
      try {
        final r = await widget.service.developer('workflow_run_get', {
          'org': widget.org,
          'id': _run['id'],
        });
        if (!mounted) return;
        setState(() => _run = r);
      } catch (_) {}
      if (mounted) _follow();
    });
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      final r = await widget.service.developer('workflow_run_cancel', {
        'org': widget.org,
        'id': _run['id'],
      });
      if (mounted)
        setState(() => _run = {..._run, 'status': r['status'] ?? 'cancelling'});
      _follow();
    } catch (e) {
      if (mounted) snack(context, '$e');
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
