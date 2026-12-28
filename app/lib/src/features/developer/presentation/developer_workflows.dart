import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_chip.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import 'developer_run_sheet.dart';
import 'developer_run_status.dart';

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

String? _jsonProblem(String text) {
  if (text.trim().isEmpty) return appL10n.workflowEmpty;
  try {
    final v = jsonDecode(text);
    return v is Map ? null : appL10n.workflowNotObject;
  } on FormatException catch (e) {
    return appL10n.workflowNotJson('${e.message}${e.offset != null ? ' (${e.offset})' : ''}');
  }
}

class Workflows extends DeveloperPage {
  const Workflows({super.key, required super.org});
  @override
  ConsumerState<Workflows> createState() => _WorkflowsState();
}

class _WorkflowsState extends DeveloperPageState<Workflows> {
  final _doc = TextEditingController();
  final _inputs = TextEditingController(text: '{}');
  final Map<String, TextEditingController> _secrets = {};
  Json? _validation;
  String _busy = '';

  @override
  DeveloperRead get read => developerWorkflowsProvider(widget.org);

  @override
  void dispose() {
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
      say(errorText(e));
      return;
    }
    if (!mounted) return;
    await showNote(context, title: context.l10n.writingWorkflows, maxWidth: 760, children: [CopyBox(text)]);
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
      if (mounted && !quiet) say(errorText(e));
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  Json? _request() {
    _useDecillionDocument();
    final problem = _jsonProblem(_doc.text) ?? _jsonProblem(_inputs.text);
    if (problem != null) {
      say(problem);
      return null;
    }
    final declared = {for (final s in asJsonMaps(_validation?['secrets'])) '${s['name']}'};
    return {
      'workflow': _doc.text,
      'inputs': jsonDecode(_inputs.text.trim().isEmpty ? '{}' : _inputs.text),
      'secrets': {
        for (final e in _secrets.entries)
          if (declared.contains(e.key) && e.value.text.isNotEmpty) e.key: e.value.text,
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
      final ok = await askFirst(
        context,
        title: context.l10n.workflowRunAsk,
        text: context.l10n.workflowRunText,
        action: context.l10n.run,
      );
      if (!ok) return;
    }
    setState(() => _busy = mode);
    try {
      final run = mode == 'plan'
          ? await call('workflow_plan', {...req, 'wait_seconds': 150})
          : await call('workflow_run', {...req, 'async': true, if (resume.isNotEmpty) 'resume_from': resume});
      if (!mounted) return;
      unawaited(reload());
      await _show(run);
    } catch (e) {
      say(errorText(e));
    } finally {
      if (mounted) setState(() => _busy = '');
    }
  }

  Future<void> _show(Json run) async {
    await showAppForm<void>(
      context,
      Builder(
        builder: (context) => RunSheet(
          org: widget.org,
          run: run,
          onResume: (id) {
            Navigator.pop(context);
            _start('run', resume: id);
          },
        ),
      ),
      maxWidth: 760,
    );
  }

  Future<void> _openRun(Json run) async {
    try {
      await _show(await call('workflow_run_get', {'id': run['id']}));
    } catch (e) {
      say(errorText(e));
    }
  }

  Widget _issue(BuildContext context, Json i) {
    final path = '${i['path'] ?? ''}', said = '${i['message']}';
    return DeveloperIssue(path.isEmpty ? said : '$path: $said', failed: i['severity'] == 'error');
  }

  Widget _editor(BuildContext context) {
    final l10n = context.l10n;
    final checked = _validation;
    return ConsoleSection(
      title: l10n.workflowInstaller,
      subtitle: l10n.workflowInstallerAbout,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.space(16),
        children: [
          AppChips(
            children: [
              AppChip(label: l10n.workflowTemplate, icon: AppIcons.spark, onTap: _starter),
              AppChip(label: l10n.workflowOpenFile, icon: AppIcons.fileInput, onTap: _open),
              AppChip(label: l10n.workflowGuide, icon: AppIcons.bookOpen, onTap: _guide),
            ],
          ),
          AppTextField(
            key: const ValueKey('workflow-document'),
            controller: _doc,
            label: l10n.workflowDocument,
            code: true,
            lines: 10,
            maxLines: 22,
            onChanged: (_) {
              if (_validation != null) setState(() => _validation = null);
            },
          ),
          AppTextField(
            key: const ValueKey('workflow-inputs'),
            controller: _inputs,
            label: l10n.workflowInputs,
            hint: '{"product": "Acme"}',
            code: true,
            maxLines: 6,
          ),
          for (final s in asJsonMaps(checked?['secrets']))
            AppTextField(
              controller: _secrets['${s['name']}'],
              label: s['required'] == true
                  ? l10n.workflowSecretRequired('${s['name']}')
                  : l10n.workflowSecret('${s['name']}'),
              help: '${s['description'] ?? ''}'.isEmpty ? l10n.workflowSecretHelp : '${s['description']}',
              obscure: true,
            ),
          if (checked?['valid'] == true)
            DeveloperIssue(
              l10n.workflowValid('${checked!['name']}', '${checked['steps']}', '${checked['assets'] ?? 0}'),
              good: true,
            ),
          for (final i in asJsonMaps(checked?['issues'])) _issue(context, i),
          ConsoleChoices([
            OutlinedButton(
              onPressed: _busy.isEmpty ? _validate : null,
              child: Text(_busy == 'validate' ? l10n.checking : l10n.workflowValidate),
            ),
            OutlinedButton(
              onPressed: _busy.isEmpty ? () => _start('plan') : null,
              child: Text(_busy == 'plan' ? l10n.workflowPlanning : l10n.plan),
            ),
            FilledButton(
              onPressed: _busy.isEmpty ? () => _start('run') : null,
              child: Text(_busy == 'run' ? l10n.starting : l10n.run),
            ),
          ]),
        ],
      ),
    );
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    return [
      _editor(context),
      ConsoleList(
        title: l10n.workflowRuns,
        empty: l10n.workflowNoRuns,
        emptyText: l10n.workflowNoRunsText,
        emptyIcon: AppIcons.network,
        rows: [
          for (final r in asJsonMaps(data['runs']))
            ConsoleRow(
              leading: IconTile(runIcon('${r['status']}')),
              title: '${r['name']}',
              status: '${r['status']}',
              subtitle: [
                if (r['mode'] == 'plan') l10n.plan else l10n.run,
                if (r['started_at'] != null) developerDate(r['started_at']),
                if ('${r['key'] ?? ''}'.isNotEmpty) l10n.workflowByKey,
              ].join(' · '),
              end: const RowArrow(),
              onTap: () => _openRun(r),
            ),
        ],
      ),
    ];
  }
}
