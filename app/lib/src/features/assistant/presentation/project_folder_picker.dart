import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/sheet_body.dart';
import '../../../design/widgets/skeleton.dart';
import '../data/assistant_reads.dart';

/// Picks a folder of the current project's computer to attach: browse the
/// workspace, then attach. Agents always get read and write access, so there
/// is nothing else to choose.
class ProjectFolderPicker extends ConsumerStatefulWidget {
  const ProjectFolderPicker({super.key, required this.space, this.onManage});

  /// Opens the page of everything that is shared; not offered from that page.
  final void Function(BuildContext context)? onManage;

  /// The project whose computer is browsed (the conversation's own).
  final String space;

  @override
  ConsumerState<ProjectFolderPicker> createState() => _ProjectFolderPickerState();
}

class _ProjectFolderPickerState extends ConsumerState<ProjectFolderPicker> {
  String path = '';

  void _open(String next) => setState(() => path = next);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final here = projectFoldersProvider((space: widget.space, path: path));
    final folders = ref.watch(here);
    final loading = folders.isLoading;
    final parts = path.isEmpty ? <String>[] : path.split('/');
    final media = MediaQuery.of(context);
    // In a sheet the folders get what the screen has.
    final height = AppSheetScope.inBottomSheetOf(context)
        ? media.size.height * .8
        : (media.size.height * .6).clamp(320.0, 560.0);
    return SafeArea(
      top: false,
      child: SizedBox(
        height: height,
        child: SheetBody(
          top: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 8, 16, 0)),
                child: PanelHeader(title: l10n.attachAProjectFolder, onClose: () => Navigator.pop(context)),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 12)),
                  children: [
                    _crumb(l10n.workspaceFolder, parts.isEmpty, () => _open('')),
                    for (var i = 0; i < parts.length; i++) ...[
                      const RowArrow(),
                      _crumb(parts[i], i == parts.length - 1, () => _open(parts.sublist(0, i + 1).join('/'))),
                    ],
                  ],
                ),
              ),
            ],
          ),
          body: _folders(folders, () => ref.invalidate(here)),
          bottom: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.onManage case final manage?) ...[
                  WideButton(
                    label: l10n.manageSharedFolders,
                    quiet: true,
                    onPressed: () {
                      Navigator.pop(context);
                      manage(context);
                    },
                  ),
                  SizedBox(height: context.space(8)),
                ],
                FilledButton(
                  onPressed: loading
                      ? null
                      : () => Navigator.pop(context, {'space': widget.space, 'path': path, 'access': 'write'}),
                  child: Text(
                    path.isEmpty ? l10n.attachTheWholeWorkspace : l10n.attachFolderNamed(parts.last),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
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

  Widget _folders(AsyncValue<List<String>> read, VoidCallback again) {
    final dirs = read.value ?? const <String>[];
    final failed = read.hasError && !read.isLoading;
    if (failed) return Center(child: SettingsError(errorText(read.error!), onRetry: again));
    if (read.isLoading && dirs.isEmpty) return const SkeletonList(itemCount: 5);
    if (dirs.isEmpty) return PanelEmpty(icon: AppIcons.folderOpen, title: context.l10n.noFoldersInside, message: '');
    return ListView(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
      children: [
        ListCard(
          children: [
            for (final d in dirs)
              QuietTile(icon: AppIcons.folder, label: d, onTap: () => _open(path.isEmpty ? d : '$path/$d')),
          ],
        ),
      ],
    );
  }
}
