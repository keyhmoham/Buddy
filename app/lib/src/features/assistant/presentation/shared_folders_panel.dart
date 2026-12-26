import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import 'assistant_common.dart';
import 'host_agent.dart';
import 'project_folder_picker.dart';

final _agents = Expando<HostAgent>();

/// This app's host agent for the signed-in person (one per app).
HostAgent hostAgentFor(AppDependencies deps) =>
    _agents[deps] ??= HostAgent(deps, confirm: _confirmOnDesktop);

/// Every command and write is confirmed on the desktop itself, on top of
/// the node's own policy.
Future<bool> _confirmOnDesktop(String tool, String summary) async {
  final context = appNavigatorKey.currentContext;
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
    final status = asJsonMap(await service.invokeAction('hostaccess', 'status'));
    final hostOn = status['host_enabled'] == true;
    final spaces = await service.fetchSpaces();
    projectNames = {for (final s in spaces) s.id: s.name};
    final hosts = hostOn
        ? jsonList(
            asJsonMap(await service.invokeAction('hostaccess', 'hosts'))['hosts'],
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
                padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 8)),
                child: Text(
                  context.l10n.project,
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
              ),
              for (final p in projectNames.entries)
                ListTile(
                  leading: const Icon(AppIcons.boxes),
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
      appL10n.data('Shared: your agents in every project can use it'),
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
                  margin: context.insets(const EdgeInsets.only(bottom: 8)),
                  child: Padding(
                    padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 4)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(AppIcons.folderSymlink),
                            SizedBox(width: context.space(10)),
                            Expanded(
                              child: Text(
                                '${f['name']}',
                                style: TextStyle(
                                  fontWeight: context.weight(700),
                                ),
                              ),
                            ),
                            PackSwitch(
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
                          style: TextStyle(fontSize: context.text.small),
                        ),
                        Row(
                          children: [
                            SegmentedChoice<String>(
                              choices: {
                                'read': context.l10n.read,
                                'write': context.l10n.readAndWrite,
                              },
                              value: '${f['access']}',
                              onChanged: (v) async {
                                final out = await runAction(
                                  context,
                                  deps,
                                  'hostaccess',
                                  'folder_set',
                                  {
                                    'id': f['id'],
                                    'access': v,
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
                                  appL10n.data('No longer shared'),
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
                  icon: const Icon(AppIcons.folderPlus),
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
          SizedBox(height: context.space(32)),
        ],
      );
    },
  );

  Widget _thisComputer(Future<void> Function() reload) => PanelSection(
    title: context.l10n.thisComputer,
    subtitle:
        context.l10n.yourAdministratorAllowsAgentsOnPeople,
    children: [
      AppSwitchTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.l10n.letAgentsUseThisComputer),
        value: agent.running,
        onChanged: busy ? null : (v) => _toggleHost(v, reload),
      ),
      for (final f in hostFolders)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(AppIcons.folder),
          title: Text(f),
          trailing: IconButton(
            tooltip: context.l10n.stopSharing,
            icon: const Icon(AppIcons.close),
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
          icon: const Icon(AppIcons.folderPlus),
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
        AppSwitchTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(AppIcons.monitor),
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

