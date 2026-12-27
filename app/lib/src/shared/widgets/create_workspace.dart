import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/context_extensions.dart';
import '../../data/providers.dart';
import '../../design/widgets/app_dialog.dart';
import '../../domain/models/space.dart';

/// Asks for a workspace name and creates it — the same flow as the
/// switcher's **New workspace** tile. Returns null if cancelled or create
/// failed (failure shows a snackbar).
Future<Workspace?> promptCreateWorkspace(
  BuildContext context,
) async {
  final name = await showAppDialog<String>(
    context: context,
    builder: (_) => const _CreateWorkspaceDialog(),
  );
  if (name == null || name.trim().isEmpty || !context.mounted) return null;
  try {
    return await context.read(buddyServiceProvider).createSpace(name.trim(), '');
  } catch (e) {
    if (!context.mounted) return null;
    context.showMessage(context.l10n.createFailed(e));
    return null;
  }
}

class _CreateWorkspaceDialog extends StatefulWidget {
  const _CreateWorkspaceDialog();
  @override
  State<_CreateWorkspaceDialog> createState() => _CreateWorkspaceDialogState();
}

class _CreateWorkspaceDialogState extends State<_CreateWorkspaceDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.newWorkspace),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
          },
          decoration: InputDecoration(labelText: context.l10n.workspaceName),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final v = controller.text.trim();
            if (v.isNotEmpty) Navigator.pop(context, v);
          },
          child: Text(context.l10n.create),
        ),
      ],
    );
  }
}
