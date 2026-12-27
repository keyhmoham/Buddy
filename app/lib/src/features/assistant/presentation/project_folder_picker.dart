import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import 'assistant_common.dart';
import '../../../data/providers.dart';

/// Picks a folder of the current project's computer to attach: browse the
/// workspace, then attach. Agents always get read and write access, so there
/// is nothing else to choose.
class ProjectFolderPicker extends ConsumerStatefulWidget {
  const ProjectFolderPicker({
    super.key,
    required this.space,
    this.onManage,
  });

  /// Opens the page of everything that is shared; not offered from that page.
  final void Function(BuildContext context)? onManage;

  /// The project whose computer is browsed (the conversation's own).
  final String space;

  @override
  ConsumerState<ProjectFolderPicker> createState() => _ProjectFolderPickerState();
}

class _ProjectFolderPickerState extends ConsumerState<ProjectFolderPicker> {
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
      final out = asJsonMap(
        await ref.read(buddyServiceProvider).invokeAction(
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
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0)),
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
                    icon: const Icon(AppIcons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
                children: [
                  _crumb(l10n.workspaceFolder, parts.isEmpty, () => _open('')),
                  for (var i = 0; i < parts.length; i++) ...[
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? AppIcons.chevronBack
                          : AppIcons.chevronForward,
                      size: context.iconSize(18),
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
              padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 12)),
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
                    icon: const Icon(AppIcons.paperclip),
                    label: Text(
                      path.isEmpty
                          ? l10n.attachTheWholeWorkspace
                          : l10n.attachFolderNamed(parts.last),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.onManage case final manage?)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        manage(context);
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
        customBorder: context.style.shapeOf(context.corners(12)),
        onTap: current ? null : onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: current ? context.weight(700) : context.weight(500),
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
          padding: context.insets(const EdgeInsets.all(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed ? AppIcons.circleAlert : AppIcons.folderOpen,
                size: context.iconSize(40),
                color: scheme.onSurfaceVariant,
              ),
              SizedBox(height: context.space(8)),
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
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
      children: [
        for (final d in dirs)
          ListTile(
            leading: Icon(AppIcons.folder, color: scheme.primary),
            title: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? AppIcons.chevronBack
                  : AppIcons.chevronForward,
            ),
            shape: context.style.shape(context.corner(12)),
            onTap: () => _open(path.isEmpty ? d : '$path/$d'),
          ),
      ],
    );
  }
}

