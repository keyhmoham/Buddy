import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../data/providers.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../domain/models/room_message.dart';
import '../../data/room_reads.dart';

/// Opens the room's conversation threads and returns the one picked (the
/// main thread, another thread, or a new one), or null when dismissed.
///
/// Every thread keeps its own history and its own context for the room's
/// agents; the room's desk, files and members are shared by all of them.
Future<RoomThread?> showRoomThreads(
  BuildContext context, {
  required String spaceId,
  required String roomId,
  required String currentId,
}) => showAdaptivePanel<RoomThread>(
  context,
  RoomThreadsPanel(spaceId: spaceId, roomId: roomId, currentId: currentId),
  maxWidth: 480,
  maxHeight: 640,
  heightFactor: .8,
);

class RoomThreadsPanel extends ConsumerStatefulWidget {
  const RoomThreadsPanel({super.key, required this.spaceId, required this.roomId, required this.currentId});
  final String spaceId;

  /// The room (its main thread's id).
  final String roomId;

  /// The thread open now (the room's id for the main thread).
  final String currentId;

  @override
  ConsumerState<RoomThreadsPanel> createState() => _RoomThreadsPanelState();
}

class _RoomThreadsPanelState extends ConsumerState<RoomThreadsPanel> {
  bool _busy = false;
  String? _error;

  FutureProvider<({RoomThread main, List<RoomThread> threads})> get _read =>
      roomThreadsProvider((space: widget.spaceId, room: widget.roomId));

  Future<void> _create() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final thread = await ref.read(buddyServiceProvider).createRoomThread(widget.spaceId, widget.roomId);
      if (mounted) Navigator.of(context).pop(thread);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.l10n.couldNotOpenAThread(e);
        });
      }
    }
  }

  Future<void> _rename(RoomThread thread) async {
    final title = await showAppDialog<String>(
      context: context,
      builder: (_) => _ThreadTitleDialog(initial: thread.title),
    );
    if (title == null || title.trim().isEmpty || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).renameRoomThread(thread.id, title.trim());
      if (mounted) ref.invalidate(_read);
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.couldNotRenameThread('$e'));
    }
  }

  Future<void> _delete(RoomThread thread) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.trash2),
        title: Text(context.l10n.delete4(thread.title)),
        content: Text(context.l10n.itsMessagesAreDeletedForEveryone),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.delete2)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).deleteRoomThread(thread.id);
      if (!mounted) return;
      // Deleting the open thread goes back to the main one.
      if (ref.read(_read).value?.main case final main? when thread.id == widget.currentId) {
        Navigator.of(context).pop(main);
        return;
      }
      if (mounted) ref.invalidate(_read);
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.couldNotDeleteThread('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final read = ref.watch(_read);
    final main = read.value?.main;
    final threads = read.value?.threads ?? const <RoomThread>[];
    final loading = read.isLoading && !read.hasValue;
    final error = _error ?? (read.hasError ? context.l10n.couldNotLoadThreads(read.error!) : null);
    final top = [
      Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 18, 12, 6)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.threads,
                    style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
                  ),
                  SizedBox(height: context.space(2)),
                  Text(
                    context.l10n.eachThreadHasItsOwnHistory,
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _busy || loading ? null : _create,
              icon: Icon(AppIcons.messageSquarePlus, size: context.iconSize(18)),
              label: Text(context.l10n.newThread),
            ),
          ],
        ),
      ),
      if (error != null)
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(20, 4, 20, 4)),
          child: Text(
            error,
            style: TextStyle(fontSize: context.text.small, color: scheme.error),
          ),
        ),
    ];
    // A sheet scrolls as a whole; the dialog hugs its list under a top that stays.
    final inSheet = AppSheetScope.inBottomSheetOf(context);
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!inSheet) ...top,
          Flexible(
            child: loading
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (inSheet) ...top,
                      Padding(
                        padding: context.insets(const EdgeInsets.all(32)),
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                    ],
                  )
                : ListView(
                    shrinkWrap: true,
                    padding: context.insets(const EdgeInsets.only(bottom: 16)),
                    children: [
                      if (inSheet) ...top,
                      Padding(
                        padding: context.insets(const EdgeInsets.fromLTRB(8, 4, 8, 0)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (main != null)
                              _tile(
                                main,
                                icon: AppIcons.messagesSquare,
                                subtitle: context.l10n.theRoomSMainConversation,
                              ),
                            if (threads.isNotEmpty) const Divider(height: 12),
                            for (final t in threads) _tile(t, icon: AppIcons.chat),
                            if (threads.isEmpty)
                              Padding(
                                padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 4)),
                                child: Text(
                                  context.l10n.noOtherThreadsYetOpenOne,
                                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(RoomThread t, {required IconData icon, String? subtitle}) {
    final selected = t.id == widget.currentId;
    final preview = t.lastBody.replaceAll(RegExp(r'\s+'), ' ').trim();
    return ListTile(
      selected: selected,
      selectedTileColor: ThemeRoles.selectedFill(context),
      shape: context.style.shape(AppShape.innerOf(context)),
      leading: Icon(icon),
      title: Text(
        t.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: context.weight(700)),
      ),
      subtitle: Text(
        preview.isNotEmpty ? preview : (subtitle ?? appL10n.data('No messages yet')),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: t.isMain
          ? (selected ? const Icon(AppIcons.check) : null)
          : AppPopupMenuButton<String>(
              tooltip: context.l10n.threadOptions,
              icon: const Icon(AppIcons.more),
              onSelected: (v) {
                if (v == 'rename') _rename(t);
                if (v == 'delete') _delete(t);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'rename',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.pencil),
                    title: Text(context.l10n.rename),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.trash2),
                    title: Text(context.l10n.deleteThread),
                  ),
                ),
              ],
            ),
      onTap: () => Navigator.of(context).pop(t),
    );
  }
}

class _ThreadTitleDialog extends StatefulWidget {
  const _ThreadTitleDialog({required this.initial});

  final String initial;

  @override
  State<_ThreadTitleDialog> createState() => _ThreadTitleDialogState();
}

class _ThreadTitleDialogState extends State<_ThreadTitleDialog> {
  late final _title = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.renameThread),
    content: TextField(
      controller: _title,
      autofocus: true,
      maxLength: 60,
      decoration: InputDecoration(labelText: context.l10n.title),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
      FilledButton(onPressed: () => Navigator.pop(context, _title.text), child: Text(context.l10n.save)),
    ],
  );
}
