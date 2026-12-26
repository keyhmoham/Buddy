import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/quiet_list.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import 'developer_run_dialog.dart';

/// A small installer to start from: a space with an agent, and a web page
/// written to the space's computer and served.
const String kWorkflowStarter = '''{
  "\$schema": "https://raw.githubusercontent.com/keyhmoham/Decillion/main/docs/workflows/workflow.schema.json",
  "decillion_workflow": "1",
  "name": "my-product",
  "inputs": {
    "product": {"type": "string", "default": "My Product"}
  },
  "steps": [
    {"id": "space", "upsert": {"resource": "space", "with": {"name": "\${{ inputs.product }}"}}},
    {"id": "agent", "upsert": {"resource": "agent", "with": {"name": "Builder", "instructions": "You build \${{ inputs.product }}."}}},
    {"id": "member", "upsert": {"resource": "space_bot", "with": {"space": "\${{ steps.space.outputs.id }}", "bot": "\${{ steps.agent.outputs.id }}"}}},
    {"id": "site", "sandbox": {
      "space": "\${{ steps.space.outputs.id }}", "start": true, "root": "site",
      "files": {"index.html": "<h1>\${{ inputs.product }}</h1>"}, "render": true,
      "proxy": {"port": 8000, "title": "\${{ inputs.product }}", "start": "python3 -m http.server 8000"}
    }}
  ],
  "outputs": {"space": "\${{ steps.space.outputs.id }}", "preview": "\${{ steps.site.outputs.proxy.url }}"}
}
''';

/// The Decillion node only accepts its own names. A document opened from
/// Buddy is rewritten in place: the format key and the toolchain names.
String decillionWorkflowDocument(String text) {
  return text
      .replaceAll(
        'https://raw.githubusercontent.com/keyhmoham/Buddy/main/docs/workflows/workflow.schema.json',
        'https://raw.githubusercontent.com/keyhmoham/Decillion/main/docs/workflows/workflow.schema.json',
      )
      .replaceAll('buddy_workflow', 'decillion_workflow')
      .replaceAll('BUDDY_DEVELOPER_API_URL', 'DECILLION_DEVELOPER_API_URL')
      .replaceAll('BUDDY_DEVELOPER_KEY', 'DECILLION_DEVELOPER_KEY')
      .replaceAll('BUDDY_APPUI_ROOT', 'DECILLION_APPUI_ROOT')
      .replaceAll('/opt/buddy-appui', '/opt/decillion-appui')
      .replaceAll('buddy-elpian', 'decillion-elpian')
      .replaceAll('buddy-appui', 'decillion-appui');
}

String? _jsonProblem(String text, {bool object = true}) {
  if (text.trim().isEmpty)
    return object ? 'Write or open a workflow first.' : null;
  try {
    final v = jsonDecode(text);
    if (object && v is! Map) return 'A workflow is a JSON object.';
    return null;
  } on FormatException catch (e) {
    return 'Not valid JSON: ${e.message}${e.offset != null ? ' (at ${e.offset})' : ''}';
  }
}

bool active(dynamic status) => status == 'running' || status == 'cancelling';

IconData statusIcon(String status) => switch (status) {
  'succeeded' => AppIcons.circleCheck,
  'planned' => AppIcons.clipboardCheck,
  'reused' => AppIcons.rotateCcw,
  'failed' || 'interrupted' => AppIcons.circleAlert,
  'rolled_back' => AppIcons.undo2,
  'cancelled' => AppIcons.circleX,
  'skipped' => AppIcons.skipForward,
  'running' || 'cancelling' => AppIcons.timer,
  _ => AppIcons.circle,
};

Color statusColor(BuildContext context, String status) {
  final scheme = Theme.of(context).colorScheme;
  return switch (status) {
    'succeeded' || 'planned' || 'reused' => Colors.green.shade600,
    'failed' || 'interrupted' || 'rolled_back' => scheme.error,
    'running' || 'cancelling' => scheme.primary,
    _ => scheme.onSurfaceVariant,
  };
}

class Workflows extends Loaded {
  const Workflows({super.key, required super.service, required super.org});
  @override
  State<Workflows> createState() => _WorkflowsState();
}

class _WorkflowsState extends LoadedState<Workflows> {
  final _doc = TextEditingController();
  final _inputs = TextEditingController(text: '{}');
  final Map<String, TextEditingController> _secrets = {};
  Json? _validation;
  String _busy = '';
  Timer? _poll;

  @override
  Future<Json> fetch() => call('workflow_runs', {'limit': 30});

  @override
  Future<void> reload() async {
    await super.reload();
    _schedulePoll();
  }

  /// While a run is going, the list follows it.
  void _schedulePoll() {
    _poll?.cancel();
    if (!mounted) return;
    if (asJsonMaps(data['runs']).any((r) => active(r['status']))) {
      _poll = Timer(const Duration(seconds: 3), reload);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _doc.dispose();
    _inputs.dispose();
    for (final c in _secrets.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _open() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Workflow', extensions: ['json']),
      ],
    );
    if (file == null) return;
    final text = decillionWorkflowDocument(await file.readAsString());
    setState(() {
      _doc.text = text;
      _validation = null;
    });
    await _validate(quiet: true);
  }

  /// How to write a rich, professional workflow — the same guide the API
  /// gives models (docs/workflows/AUTHORING.md).
  Future<void> _guide() async {
    final String text;
    try {
      text = '${(await call('workflow_guide'))['content'] ?? ''}';
    } catch (e) {
      if (mounted) snack(context, '$e');
      return;
    }
    if (!mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Writing workflows'),
        content: SizedBox(
          width: 760,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: context.text.label,
                height: 1.4,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: text)),
            child: const Text('Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _starter() {
    setState(() {
      _doc.text = kWorkflowStarter;
      _validation = null;
    });
    unawaited(_validate(quiet: true));
  }

  void _useDecillionDocument() {
    final next = decillionWorkflowDocument(_doc.text);
    if (next != _doc.text) _doc.text = next;
  }

  Future<void> _validate({bool quiet = false}) async {
    _useDecillionDocument();
    final problem = _jsonProblem(_doc.text);
    if (problem != null) {
      setState(
        () => _validation = {
          'valid': false,
          'issues': [
            {'severity': 'error', 'path': '', 'message': problem},
          ],
        },
      );
      return;
    }
    setState(() => _busy = 'validate');
    try {
      final v = await call('workflow_validate', {'workflow': _doc.text});
      if (!mounted) return;
      setState(() {
        _validation = v;
        for (final s in asJsonMaps(v['secrets'])) {
          _secrets.putIfAbsent('${s['name']}', TextEditingController.new);
        }
      });
    } catch (e) {
      if (mounted && !quiet) snack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  Json? _request() {
    _useDecillionDocument();
    final problem = _jsonProblem(_doc.text) ?? _jsonProblem(_inputs.text);
    if (problem != null) {
      snack(context, problem);
      return null;
    }
    final declared = {
      for (final s in asJsonMaps(_validation?['secrets'])) '${s['name']}',
    };
    return {
      'workflow': _doc.text,
      'inputs': jsonDecode(_inputs.text.trim().isEmpty ? '{}' : _inputs.text),
      'secrets': {
        for (final e in _secrets.entries)
          if (declared.contains(e.key) && e.value.text.isNotEmpty)
            e.key: e.value.text,
      },
    };
  }

  Future<void> _start(String mode, {String resume = ''}) async {
    // A resume runs the earlier run's document with its inputs again; only
    // the secrets, never stored, are given anew.
    final req = resume.isEmpty
        ? _request()
        : <String, dynamic>{
            'secrets': {
              for (final e in _secrets.entries)
                if (e.value.text.isNotEmpty) e.key: e.value.text,
            },
          };
    if (req == null) return;
    if (mode == 'run' && resume.isEmpty) {
      final ok = await confirm(
        context,
        'Run this workflow?',
        'It acts as you: it can create and change spaces, agents, apps, '
            'keys and your organization\'s platform, and spend from its '
            'wallet. Plan it first to see what it would do.',
        action: 'Run',
      );
      if (!ok) return;
    }
    setState(() => _busy = mode);
    try {
      final run = mode == 'plan'
          ? await call('workflow_plan', {...req, 'wait_seconds': 150})
          : await call('workflow_run', {
              ...req,
              'async': true,
              if (resume.isNotEmpty) 'resume_from': resume,
            });
      if (!mounted) return;
      unawaited(reload());
      await _show(run);
    } catch (e) {
      if (mounted) snack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  Future<void> _show(Json run) async {
    await showAppDialog<void>(
      context: context,
      builder: (context) => RunDialog(
        service: widget.service,
        org: widget.org,
        run: run,
        onResume: (id) {
          Navigator.pop(context);
          _start('run', resume: id);
        },
      ),
    );
    if (mounted) await reload();
  }

  Future<void> _openRun(Json run) async {
    try {
      await _show(await call('workflow_run_get', {'id': run['id']}));
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  Widget _issues(BuildContext context) {
    final v = _validation;
    if (v == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final issues = asJsonMaps(v['issues']);
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: AppSpacing.sm)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (v['valid'] == true)
            Row(
              children: [
                Icon(
                  AppIcons.circleCheck,
                  size: context.iconSize(18),
                  color: Colors.green.shade600,
                ),
                SizedBox(width: context.space(AppSpacing.xs)),
                Expanded(
                  child: Text(
                    'Valid: ${v['name']} · ${v['steps']} step(s) · ${v['assets'] ?? 0} asset(s)',
                    style: TextStyle(color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          for (final i in issues)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 4)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    i['severity'] == 'error'
                        ? AppIcons.circleAlert
                        : AppIcons.warning,
                    size: context.iconSize(18),
                    color: i['severity'] == 'error'
                        ? scheme.error
                        : Colors.orange.shade700,
                  ),
                  SizedBox(width: context.space(AppSpacing.xs)),
                  Expanded(
                    child: SelectableText(
                      '${'${i['path']}'.isEmpty ? '' : '${i['path']}: '}${i['message']}',
                      style: TextStyle(fontSize: context.text.label),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _editor(BuildContext context) {
    final secrets = asJsonMaps(_validation?['secrets']);
    return DeveloperCard(
      title: 'Installer',
      icon: AppIcons.network,
      trailing: Wrap(
        spacing: context.space(AppSpacing.xs),
        children: [
          TextButton.icon(
            onPressed: _open,
            icon: Icon(AppIcons.fileInput, size: context.iconSize(18)),
            label: const Text('Open file'),
          ),
          TextButton.icon(
            onPressed: _guide,
            icon: Icon(AppIcons.bookOpen, size: context.iconSize(18)),
            label: const Text('Writing guide'),
          ),
          TextButton.icon(
            onPressed: _starter,
            icon: Icon(AppIcons.spark, size: context.iconSize(18)),
            label: const Text('Start from a template'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'One JSON document that brings a product up in order — your '
            'organization\'s platform and keys, spaces, agents, apps, and '
            'an app\'s full source installed and served on a space\'s '
            'computer. Running it again changes only what differs.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          SizedBox(height: context.space(AppSpacing.sm)),
          TextField(
            key: const ValueKey('workflow-document'),
            controller: _doc,
            minLines: 10,
            maxLines: 22,
            style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label),
            decoration: const InputDecoration(
              labelText: 'Workflow (JSON)',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_validation != null) setState(() => _validation = null);
            },
          ),
          SizedBox(height: context.space(AppSpacing.sm)),
          TextField(
            key: const ValueKey('workflow-inputs'),
            controller: _inputs,
            minLines: 1,
            maxLines: 6,
            style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label),
            decoration: const InputDecoration(
              labelText: 'Inputs (JSON object)',
              hintText: '{"product": "Acme"}',
              border: OutlineInputBorder(),
            ),
          ),
          for (final s in secrets) ...[
            SizedBox(height: context.space(AppSpacing.sm)),
            TextField(
              controller: _secrets['${s['name']}'],
              obscureText: true,
              decoration: InputDecoration(
                labelText:
                    'Secret ${s['name']}${s['required'] == true ? ' (required)' : ''}',
                helperText: '${s['description'] ?? ''}'.isEmpty
                    ? 'Never stored; hidden in the run\'s report.'
                    : '${s['description']}',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          _issues(context),
          SizedBox(height: context.space(AppSpacing.sm)),
          Wrap(
            spacing: context.space(AppSpacing.sm),
            runSpacing: context.space(AppSpacing.xs),
            children: [
              OutlinedButton.icon(
                onPressed: _busy.isEmpty ? () => _validate() : null,
                icon: Icon(AppIcons.listChecks, size: context.iconSize(18)),
                label: Text(_busy == 'validate' ? 'Checking…' : 'Validate'),
              ),
              OutlinedButton.icon(
                onPressed: _busy.isEmpty ? () => _start('plan') : null,
                icon: Icon(AppIcons.clipboardCheck, size: context.iconSize(18)),
                label: Text(_busy == 'plan' ? 'Planning…' : 'Plan'),
              ),
              FilledButton.icon(
                onPressed: _busy.isEmpty ? () => _start('run') : null,
                icon: Icon(AppIcons.play, size: context.iconSize(18)),
                label: Text(_busy == 'run' ? 'Starting…' : 'Run'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _runs(BuildContext context) {
    final runs = asJsonMaps(data['runs']);
    return DeveloperCard(
      title: 'Runs',
      icon: AppIcons.history,
      trailing: IconButton(
        tooltip: 'Refresh',
        onPressed: reload,
        icon: const Icon(AppIcons.refreshCw),
      ),
      child: runs.isEmpty
          ? empty(context, 'No runs yet. Plan or run a workflow above.')
          : Column(
              children: [
                for (final r in runs)
                  QuietTile(
                    icon: statusIcon('${r['status']}'),
                    label: '${r['name']}',
                    subtitle:
                        '${r['status']} · ${r['mode']} · ${developerDate(r['started_at'])}${'${r['key'] ?? ''}'.isEmpty ? '' : ' · API key'}',
                    trailing: const Icon(AppIcons.chevronForward),
                    onTap: () => _openRun(r),
                  ),
              ],
            ),
    );
  }

  @override
  Widget content(BuildContext context) => ListView(
    padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
    children: [_editor(context), _runs(context)],
  );
}
