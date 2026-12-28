import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/widgets/app_form.dart';
import '../data/workspace_files.dart';

/// Makes a change to the workspace's files. It does not wake the computer:
/// only when the node says the change needs it (a very large file, or what
/// the provider cannot do while it sleeps) is the person asked, and the
/// change made again waking it. True when the change was made.
Future<bool> runWorkspaceChange(
  BuildContext context,
  Future<void> Function({required bool wake}) change, {
  String done = '',
}) async {
  try {
    await change(wake: false);
  } on WorkspaceNeedsComputer catch (e) {
    if (!context.mounted) return false;
    final wake = await askFirst(
      context,
      title: context.l10n.wakeTheComputer,
      text: context.l10n.theComputerIsAsleepOtherChanges(e.message),
      action: context.l10n.wakeAndContinue,
    );
    if (!wake || !context.mounted) return false;
    try {
      await change(wake: true);
    } catch (e) {
      if (context.mounted) context.showMessage(errorText(e));
      return false;
    }
  } catch (e) {
    if (context.mounted) context.showMessage(errorText(e));
    return false;
  }
  if (done.isNotEmpty && context.mounted) context.showMessage(done);
  return true;
}

/// Asks for a file or folder name; null when cancelled.
Future<String?> askFileName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
  String hint = '',
}) => askText(
  context,
  title: title,
  action: action,
  initial: initial,
  hint: hint,
  check: (name) => name.contains('/') || name.contains('\\')
      ? context.l10n.aNameCannotContainASlash
      : name == '.' || name == '..'
      ? context.l10n.thatNameIsReserved
      : null,
);

/// Asks before deleting; true to delete.
Future<bool> confirmFileDelete(BuildContext context, WorkspaceEntry entry) async => await askFirst(
  context,
  title: context.l10n.delete(entry.name),
  text: entry.isDirectory ? context.l10n.theFolderAndEverythingInIt : context.l10n.theFileIsDeletedForEveryone,
  action: context.l10n.delete2,
  danger: true,
);
