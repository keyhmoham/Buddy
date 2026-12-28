import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/action_list.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/settings_kit.dart';
import '../data/assistant_reads.dart';
import 'assistant_common.dart';
import 'host_agent.dart';
import 'project_folder_picker.dart';

/// This app's host agent for the signed-in person (one per app).
final hostAgentProvider = Provider<HostAgent>((ref) => HostAgent(ref.watch(buddyServiceProvider)));

/// The folders a person shares with their own agents. They come from the
/// person's project computers: a folder of one project's workspace, which
/// their agents in every project then read (or, with write access, change).
/// Only where an administrator allowed agents on people's own computers does
/// a desktop app also offer "This computer", limited to folders shared there.
class SharedFoldersPanel extends ConsumerStatefulWidget {
  const SharedFoldersPanel({super.key});

  @override
  ConsumerState<SharedFoldersPanel> createState() => _SharedFoldersPanelState();
}

class _SharedFoldersPanelState extends ConsumerState<SharedFoldersPanel> {
  late final agent = ref.read(hostAgentProvider);
  late List<String> hostFolders = [...agent.folders];
  bool busy = false;

  Future<void> _share(Map<String, dynamic> projectNames, Future<void> Function() reload) async {
    // Here there is no current project: pick one first (skipped with one).
    var space = projectNames.keys.isEmpty ? '' : projectNames.keys.first;
    if (projectNames.length > 1) {
      final chosen = await showActions<String>(context, [
        for (final p in projectNames.entries) (value: p.key, icon: AppIcons.boxes, label: '${p.value}', danger: false),
      ], title: context.l10n.project);
      if (chosen == null || !mounted) return;
      space = chosen;
    }
    if (space.isEmpty) return;
    final picked = await showAppPicker<Map<String, dynamic>>(
      context: context,
      builder: (_) => ProjectFolderPicker(space: space),
    );
    if (picked == null || !mounted) return;
    final out = await runAction(
      context,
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
        context.showMessage(errorText(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _addHostFolder() async {
    final path = await getDirectoryPath(confirmButtonText: context.l10n.shareWithMyAgents);
    if (path != null && !hostFolders.contains(path)) {
      setState(() => hostFolders = [...hostFolders, path]);
    }
  }

  /// Every folder of a project that agents may use: how, whether for now, and
  /// how to stop.
  Future<void> _folder(Map<String, dynamic> f, Future<void> Function() reload) async {
    final chosen = await showAppForm<String>(context, _FolderSheet(folder: f), maxWidth: 440);
    if (chosen == null || !mounted) return;
    final out = chosen == 'stop'
        ? await runAction(context, 'hostaccess', 'folder_unshare', {'id': f['id']}, appL10n.data('No longer shared'))
        : await runAction(context, 'hostaccess', 'folder_set', {
            'id': f['id'],
            'access': chosen == 'off' ? f['access'] : chosen,
            'enabled': chosen != 'off',
          });
    if (out != null) await reload();
  }

  @override
  Widget build(BuildContext context) => LoadedPanel(
    title: context.l10n.sharedFolders,
    read: sharedFoldersProvider,
    body: (context, data, reload) {
      final names = asJsonMap(data['projects']);
      final hostOn = data['host_enabled'] == true;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            caption: context.l10n.fromYourProjects,
            footer: context.l10n.shareAFolderOfAProject,
            children: [
              for (final f in jsonList(data['folders']))
                QuietTile(
                  icon: AppIcons.folder,
                  label: '${f['name']}',
                  subtitle:
                      '${_access(context, f)} · '
                      '${context.l10n.projectWorkspacePath('${names[f['space_id']] ?? context.l10n.aProject}', '${f['path']}')}',
                  onTap: () => _folder(f, reload),
                ),
              QuietTile(
                icon: AppIcons.folderPlus,
                label: context.l10n.shareAFolder,
                onTap: names.isEmpty ? null : () => _share(names, reload),
              ),
            ],
          ),
          if (HostAgent.supported)
            hostOn
                ? _thisComputer(reload)
                : SettingsGroup(
                    caption: context.l10n.thisComputer,
                    children: [SettingsEmpty(icon: AppIcons.monitor, title: context.l10n.agentsCannotReachPeopleSOwn)],
                  ),
          if (hostOn) _hosts(jsonList(data['hosts']), reload),
        ],
      );
    },
  );

  static String _access(BuildContext context, Map<String, dynamic> f) => f['enabled'] != true
      ? context.l10n.off
      : f['access'] == 'write'
      ? context.l10n.readAndWrite
      : context.l10n.read;

  Widget _thisComputer(Future<void> Function() reload) => SettingsGroup(
    caption: context.l10n.thisComputer,
    footer: context.l10n.agentsMayWorkOnThisComputer,
    children: [
      QuietSwitchTile(
        icon: AppIcons.monitor,
        label: context.l10n.letAgentsUseThisComputer,
        value: agent.running,
        onChanged: busy ? null : (v) => _toggleHost(v, reload),
      ),
      for (final f in hostFolders)
        QuietTile(
          icon: AppIcons.folder,
          label: f,
          trailing: RoundAction(
            icon: AppIcons.close,
            tooltip: context.l10n.stopSharing,
            onPressed: busy
                ? null
                : () async {
                    setState(() => hostFolders = hostFolders.where((x) => x != f).toList());
                    if (agent.running) await _toggleHost(hostFolders.isNotEmpty, reload);
                  },
          ),
        ),
      QuietTile(
        icon: AppIcons.folderPlus,
        label: context.l10n.shareAFolderOfThisComputer,
        onTap: busy
            ? null
            : () async {
                await _addHostFolder();
                if (agent.running) await _toggleHost(true, reload);
              },
      ),
    ],
  );

  Widget _hosts(List<Map<String, dynamic>> hosts, Future<void> Function() reload) => SettingsGroup(
    caption: context.l10n.yourComputers,
    children: [
      if (hosts.isEmpty) SettingsEmpty(icon: AppIcons.monitor, title: context.l10n.noneConnected),
      for (final h in hosts)
        QuietSwitchTile(
          icon: AppIcons.monitor,
          label: '${h['name']} · ${h['platform']}',
          subtitle: jsonStrings(h['folders']).join('\n'),
          value: h['enabled'] == true,
          onChanged: (v) async {
            final out = await runAction(context, 'hostaccess', 'set_enabled', {'host': h['id'], 'enabled': v});
            if (out != null) await reload();
          },
        ),
    ],
  );
}

/// What agents may do with one shared folder; pops 'read', 'write', 'off' or
/// 'stop'.
class _FolderSheet extends StatelessWidget {
  const _FolderSheet({required this.folder});
  final Map<String, dynamic> folder;

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: '${folder['name']}',
    subtitle: context.l10n.whatAgentsMayDoWithIt,
    submit: context.l10n.stopSharing,
    destructive: true,
    cancels: false,
    onSubmit: () => Navigator.pop(context, 'stop'),
    children: [
      AppChoiceList<String>(
        choices: [
          AppChoice('read', context.l10n.read),
          AppChoice('write', context.l10n.readAndWrite),
          AppChoice('off', context.l10n.nothingForNow),
        ],
        value: folder['enabled'] == true ? '${folder['access']}' : 'off',
        onChanged: (v) => Navigator.pop(context, v),
      ),
    ],
  );
}
