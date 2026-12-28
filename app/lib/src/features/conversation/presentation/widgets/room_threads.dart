import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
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
}) => showAppForm<RoomThread>(
  context,
  RoomThreadsPanel(spaceId: spaceId, roomId: roomId, currentId: currentId),
  maxWidth: 480,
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
          _error = context.l10n.couldNotOpenAThread(errorText(e));
        });
      }
    }
  }

  Future<void> _rename(RoomThread thread) async {
    final title = await askText(context, title: context.l10n.renameThread, initial: thread.title, maxLength: 60);
    if (title == null || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).renameRoomThread(thread.id, title);
      if (mounted) ref.invalidate(_read);
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.couldNotRenameThread(errorText(e)));
    }
  }

  Future<void> _delete(RoomThread thread) async {
    final ok = await askFirst(
      context,
      title: context.l10n.delete4(thread.title),
      text: context.l10n.itsMessagesAreDeletedForEveryone,
      action: context.l10n.delete2,
      danger: true,
    );
    if (!ok || !mounted) return;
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
      if (mounted) setState(() => _error = context.l10n.couldNotDeleteThread(errorText(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(_read);
    final all = read.value;
    return AppFormFrame(
      title: context.l10n.threads,
      subtitle: context.l10n.eachThreadHasItsOwnHistory,
      submit: context.l10n.newThread,
      cancels: false,
      busy: _busy,
      error: _error ?? '',
      onSubmit: all == null ? null : _create,
      children: [
        if (all != null)
          ListCard(
            children: [
              _tile(all.main, icon: AppIcons.messagesSquare, empty: context.l10n.theRoomSMainConversation),
              for (final t in all.threads) _tile(t, icon: AppIcons.chat, empty: context.l10n.noMessagesYet),
            ],
          )
        else if (read.hasError)
          SettingsError(context.l10n.couldNotLoadThreads(errorText(read.error!)), onRetry: () => ref.invalidate(_read))
        else
          const SkeletonList(itemCount: 3, padding: EdgeInsets.zero),
      ],
    );
  }

  Widget _tile(RoomThread t, {required IconData icon, required String empty}) {
    final preview = t.lastBody.replaceAll(RegExp(r'\s+'), ' ').trim();
    return QuietTile(
      icon: icon,
      label: t.title,
      subtitle: preview.isNotEmpty ? preview : empty,
      selected: t.id == widget.currentId,
      trailing: t.isMain
          ? const SizedBox.shrink()
          : AppPopupMenuButton<String>(
              tooltip: context.l10n.threadOptions,
              icon: const Icon(AppIcons.more),
              onSelected: (v) => v == 'rename' ? _rename(t) : _delete(t),
              itemBuilder: (_) => [
                menuItem('rename', AppIcons.pencil, context.l10n.rename),
                menuItem('delete', AppIcons.trash2, context.l10n.deleteThread, danger: true),
              ],
            ),
      onTap: () => Navigator.of(context).pop(t),
    );
  }
}
