import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/context_extensions.dart';
import '../../core/utils/error_text.dart';
import '../../data/providers.dart';
import '../../design/widgets/app_form.dart';
import '../../domain/models/space.dart';

/// Asks for a workspace name and creates it — the same flow as the
/// switcher's **New workspace** tile. Returns null if cancelled or create
/// failed (failure shows a snackbar).
Future<Workspace?> promptCreateWorkspace(BuildContext context) async {
  final name = await askText(
    context,
    title: context.l10n.newWorkspace,
    label: context.l10n.workspaceName,
    action: context.l10n.create,
  );
  if (name == null || !context.mounted) return null;
  try {
    return await context.read(tootiServiceProvider).createSpace(name, '');
  } catch (e) {
    if (!context.mounted) return null;
    context.showMessage(context.l10n.createFailed(errorText(e)));
    return null;
  }
}
