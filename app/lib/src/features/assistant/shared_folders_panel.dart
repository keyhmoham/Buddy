import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_dependencies.dart';
import '../../core/l10n/l10n.dart';
import '../../shared/widgets/glass_surface.dart';
import '../../shared/widgets/overlay_panels.dart';
import 'assistant_common.dart';
import 'host_agent.dart';

final _agents = Expando<HostAgent>();

/// This app's host agent for the signed-in person (one per app).
HostAgent hostAgentFor(AppDependencies deps) =>
    _agents[deps] ??= HostAgent(deps, confirm: _confirmOnDesktop);

/// Every command and write is confirmed on the desktop itself, on top of
/// the node's own policy.
Future<bool> _confirmOnDesktop(String tool, String summary) async {
  final context = BuddyApp.navigatorKey.currentContext;
  if (context == null) return false;
  final ok = await showAppDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(
        tool == 'host_exec'
            ? context.l10n.anAgentWantsToRunA
            : context.l10n.anAgentWantsToChangeA,
      ),
      content: SelectableText(
        summary,
        style: const TextStyle(fontFamily: 'monospace'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.refuse),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.l10n.allow),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// The folders a person shares with their own agents. They come from the
/// person's project computers: a folder of one project's workspace, which
/// their agents in every project then read (or, with write access, change).
/// Only where an administrator allowed agents on people's own computers does
/// a desktop app also offer "This computer", limited to folders shared there.
class SharedFoldersPanel extends StatefulWidget {
  const SharedFoldersPanel({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<SharedFoldersPanel> createState() => _SharedFoldersPanelState();
}

class _SharedFoldersPanelState extends State<SharedFoldersPanel> {
  late final agent = hostAgentFor(widget.dependencies);
  late List<String> hostFolders = [...agent.folders];
  Map<String, String> projectNames = const {};
  bool busy = false;

  AppDependencies get deps => widget.dependencies;

  Future<Map<String, dynamic>> _load() async {
    final service = deps.service;
    final status = jsonMap(await service.invokeAction('hostaccess', 'status'));
    final hostOn = status['host_enabled'] == true;
    final spaces = await service.fetchSpaces();
    projectNames = {for (final s in spaces) s.id: s.name};
    final hosts = hostOn
        ? jsonList(
            jsonMap(await service.invokeAction('hostaccess', 'hosts'))['hosts'],
          )
        : const <Map<String, dynamic>>[];
    return {...status, 'hosts': hosts};
  }

  Future<void> _share(Future<void> Function() reload) async {
    // Here there is no current project: pick one first (skipped with one).
    var space = projectNames.keys.isEmpty ? '' : projectNames.keys.first;
    if (projectNames.length > 1) {
      final chosen = await showAppPicker<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Text(
                  context.l10n.project,
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              for (final p in projectNames.entries)
                ListTile(
                  leading: const Icon(Icons.workspaces_outline),
                  title: Text(p.value),
                  onTap: () => Navigator.pop(ctx, p.key),
                ),
            ],
          ),
        ),
      );
      if (chosen == null || !mounted) return;
      space = chosen;
    }
    if (space.isEmpty) return;
    final picked = await showAppPicker<Map<String, dynamic>>(
      context: context,
      builder: (_) => ProjectFolderPicker(dependencies: deps, space: space),
    );
    if (picked == null || !mounted) return;
    final out = await runAction(
      context,
      deps,
      'hostaccess',
      'folder_share',
      picked,
      'Shared: your agents in every project can use it',
    );
    if (out != null) await reload();
  }

  Future<void> _toggleHost(bool on, Future<void> Function() reload) async {
    setState(() => busy = true);
    try {
      if (on) {
        if (hostFolders.isEmpty) await _addHostFolder();
        if (hostFolders.isEmpty) return;
        await agent.start(hostFolders);
      } else {
        await agent.stop();
      }
      await reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _addHostFolder() async {
    final path = await getDirectoryPath(
      confirmButtonText: context.l10n.shareWithMyAgents,
    );
    if (path != null && !hostFolders.contains(path))
      setState(() => hostFolders = [...hostFolders, path]);
  }

  @override
  Widget build(BuildContext context) => LoadedPanel(
    title: context.l10n.sharedFolders,
    load: _load,
    build: (context, data, reload) {
      final folders = jsonList(data['folders']);
      final hostOn = data['host_enabled'] == true;
      return ListView(
        children: [
          PanelSection(
            title: context.l10n.fromYourProjects,
            subtitle:
                context.l10n.shareAFolderOfAProject,
            children: [
              if (folders.isEmpty) Text(context.l10n.nothingSharedYet),
              for (final f in folders)
                AppCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.folder_shared_outlined),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${f['name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Switch(
                              value: f['enabled'] == true,
                              onChanged: (v) async {
                                final out = await runAction(
                                  context,
                                  deps,
                                  'hostaccess',
                                  'folder_set',
                                  {
                                    'id': f['id'],
                                    'access': f['access'],
                                    'enabled': v,
                                  },
                                );
                                if (out != null) await reload();
                              },
                            ),
                          ],
                        ),
                        Text(
                          context.l10n.projectWorkspacePath('${projectNames[f['space_id']] ?? context.l10n.aProject}', '${f['path']}'),
                          style: const TextStyle(fontSize: 12),
                        ),
                        Row(
                          children: [
                            SegmentedButton<String>(
                              segments: [
                                ButtonSegment(
                                  value: 'read',
                                  label: Text(context.l10n.read),
                                ),
                                ButtonSegment(
                                  value: 'write',
                                  label: Text(context.l10n.readAndWrite),
                                ),
                              ],
                              selected: {'${f['access']}'},
                              onSelectionChanged: (v) async {
                                final out = await runAction(
                                  context,
                                  deps,
                                  'hostaccess',
                                  'folder_set',
                                  {
                                    'id': f['id'],
                                    'access': v.first,
                                    'enabled': f['enabled'] == true,
                                  },
                                );
                                if (out != null) await reload();
                              },
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () async {
                                final out = await runAction(
                                  context,
                                  deps,
                                  'hostaccess',
                                  'folder_unshare',
                                  {'id': f['id']},
                                  'No longer shared',
                                );
                                if (out != null) await reload();
                              },
                              child: Text(context.l10n.stopSharing),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: projectNames.isEmpty ? null : () => _share(reload),
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(context.l10n.shareAFolder),
                ),
              ),
            ],
          ),
          if (hostOn && HostAgent.supported) _thisComputer(reload),
          if (hostOn) _hosts(jsonList(data['hosts']), reload),
          if (!hostOn && HostAgent.supported)
            PanelSection(
              title: context.l10n.thisComputer,
              children: [
                Text(
                  context.l10n.agentsCannotReachPeopleSOwn,
                ),
              ],
            ),
          const SizedBox(height: 32),
        ],
      );
    },
  );

  Widget _thisComputer(Future<void> Function() reload) => PanelSection(
    title: context.l10n.thisComputer,
    subtitle:
        context.l10n.yourAdministratorAllowsAgentsOnPeople,
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.l10n.letAgentsUseThisComputer),
        value: agent.running,
        onChanged: busy ? null : (v) => _toggleHost(v, reload),
      ),
      for (final f in hostFolders)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.folder_outlined),
          title: Text(f),
          trailing: IconButton(
            tooltip: context.l10n.stopSharing,
            icon: const Icon(Icons.close_rounded),
            onPressed: busy
                ? null
                : () async {
                    setState(
                      () => hostFolders = hostFolders
                          .where((x) => x != f)
                          .toList(),
                    );
                    if (agent.running)
                      await _toggleHost(hostFolders.isNotEmpty, reload);
                  },
          ),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: busy
              ? null
              : () async {
                  await _addHostFolder();
                  if (agent.running) await _toggleHost(true, reload);
                },
          icon: const Icon(Icons.create_new_folder_outlined),
          label: Text(context.l10n.shareAFolderOfThisComputer),
        ),
      ),
    ],
  );

  Widget _hosts(
    List<Map<String, dynamic>> hosts,
    Future<void> Function() reload,
  ) => PanelSection(
    title: context.l10n.yourComputers,
    children: [
      if (hosts.isEmpty) Text(context.l10n.noneConnected),
      for (final h in hosts)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.computer_rounded),
          title: Text('${h['name']} · ${h['platform']}'),
          subtitle: Text(jsonStrings(h['folders']).join('\n')),
          value: h['enabled'] == true,
          onChanged: (v) async {
            final out = await runAction(
              context,
              deps,
              'hostaccess',
              'set_enabled',
              {'host': h['id'], 'enabled': v},
            );
            if (out != null) await reload();
          },
        ),
    ],
  );
}

/// Picks a folder of the current project's computer to attach: browse the
/// workspace, then attach. Agents always get read and write access, so there
/// is nothing else to choose.
class ProjectFolderPicker extends StatefulWidget {
  const ProjectFolderPicker({
    super.key,
    required this.dependencies,
    required this.space,
  });
  final AppDependencies dependencies;

  /// The project whose computer is browsed (the conversation's own).
  final String space;

  @override
  State<ProjectFolderPicker> createState() => _ProjectFolderPickerState();
}

class _ProjectFolderPickerState extends State<ProjectFolderPicker> {
  String path = '';
  List<String> dirs = const [];
  String note = '';
  bool failed = false;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _list();
  }

  Future<void> _list() async {
    setState(() {
      loading = true;
      note = '';
      failed = false;
    });
    try {
      final out = jsonMap(
        await widget.dependencies.service.invokeAction(
          'spaces',
          'sandbox_files',
          body: {'space': widget.space, 'operation': 'list', 'path': path},
        ),
      );
      final items = jsonList(out['items']);
      if (!mounted) return;
      setState(() {
        dirs = [
          for (final i in items)
            if (i['type'] == 'dir') '${i['name']}',
        ]..sort();
        failed = out['ok'] == false;
        note = failed ? '${out['error'] ?? ''}' : '';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          dirs = const [];
          failed = true;
          note = errorText(e);
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _open(String next) {
    path = next;
    _list();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final parts = path.isEmpty ? <String>[] : path.split('/');
    final media = MediaQuery.of(context);
    final height = (media.size.height * .6).clamp(320.0, 560.0);
    return SafeArea(
      top: false,
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.attachAProjectFolder,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.cancel,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _crumb(l10n.workspaceFolder, parts.isEmpty, () => _open('')),
                  for (var i = 0; i < parts.length; i++) ...[
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    _crumb(
                      parts[i],
                      i == parts.length - 1,
                      () => _open(parts.sublist(0, i + 1).join('/')),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(
              height: 2,
              child: loading ? const LinearProgressIndicator() : null,
            ),
            Expanded(child: _list_(context)),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: loading
                        ? null
                        : () => Navigator.pop(context, {
                            'space': widget.space,
                            'path': path,
                            'access': 'write',
                          }),
                    icon: const Icon(Icons.attach_file_rounded),
                    label: Text(
                      path.isEmpty
                          ? l10n.attachTheWholeWorkspace
                          : l10n.attachFolderNamed(parts.last),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      openPanel(
                        context,
                        SharedFoldersPanel(dependencies: widget.dependencies),
                      );
                    },
                    child: Text(l10n.manageSharedFolders),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _crumb(String label, bool current, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: current ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: current ? FontWeight.w700 : FontWeight.w500,
              color: current ? scheme.onSurface : scheme.primary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _list_(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (note.isNotEmpty || (dirs.isEmpty && !loading)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed ? Icons.error_outline_rounded : Icons.folder_open_rounded,
                size: 40,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                failed ? note : context.l10n.noFoldersInside,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (failed)
                TextButton(
                  onPressed: _list,
                  child: Text(context.l10n.retry),
                ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        for (final d in dirs)
          ListTile(
            leading: Icon(Icons.folder_rounded, color: scheme.primary),
            title: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () => _open(path.isEmpty ? d : '$path/$d'),
          ),
      ],
    );
  }
}

/// Lets the person pick a folder of the current project's computer to attach
/// to a message: it is shared with their own agents (read and write) and
/// returned for the message to carry as "folder:<id>". Returns null when
/// cancelled.
Future<Map<String, dynamic>?> attachProjectFolder(
    BuildContext context, AppDependencies deps,
    {String initialSpace = ''}) async {
  var space = initialSpace;
  if (space.isEmpty) {
    final spaces = await deps.service.fetchSpaces();
    if (!context.mounted) return null;
    if (spaces.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.youHaveNoProjectsWithA)));
      return null;
    }
    space = spaces.first.id;
  }
  final picked = await showAppPicker<Map<String, dynamic>>(
    context: context,
    maxWidth: 480,
    maxHeight: 620,
    builder: (_) => ProjectFolderPicker(dependencies: deps, space: space),
  );
  if (picked == null || !context.mounted) return null;
  final out = await runAction(context, deps, 'hostaccess', 'folder_share', picked);
  final folder = jsonMap(out?['folder']);
  return folder.isEmpty ? null : folder;
}
