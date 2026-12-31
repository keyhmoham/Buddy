import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import 'assistant_common.dart';
import 'project_folder_picker.dart';

/// Lets the person pick a folder of the current project's computer to attach
/// to a message: it is shared with their own agents (read and write) and
/// returned for the message to carry as `folder:<id>`. Returns null when
/// cancelled.
Future<Map<String, dynamic>?> attachProjectFolder(BuildContext context, {String initialSpace = ''}) async {
  var space = initialSpace;
  if (space.isEmpty) {
    final spaces = await context.read(mySpacesProvider.future);
    if (!context.mounted) return null;
    if (spaces.isEmpty) {
      context.showMessage(context.l10n.youHaveNoProjectsWithA);
      return null;
    }
    space = spaces.first.id;
  }
  final picked = await showAppPicker<Map<String, dynamic>>(
    context: context,
    maxWidth: 480,
    maxHeight: 620,
    builder: (_) => ProjectFolderPicker(
      space: space,
      onManage: (context) => AppRoutes.current.open(context, AppPaths.sharedFolders),
    ),
  );
  if (picked == null || !context.mounted) return null;
  final out = await runAction(context, 'hostaccess', 'folder_share', picked);
  final folder = asJsonMap(out?['folder']);
  return folder.isEmpty ? null : folder;
}
