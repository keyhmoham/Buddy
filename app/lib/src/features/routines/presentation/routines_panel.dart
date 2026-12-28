import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/sheet_body.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/soft_card.dart';
import 'routine_form.dart';
import 'routine_row.dart';
import 'routine_time_text.dart';

/// Opens the per-room routines manager as a floating panel (a bottom sheet on
/// compact widths), the same as the messenger and requests panels. Lists,
/// creates, edits, pauses and deletes delayed / periodic routines for the room.
Future<void> showRoutinesSheet(
  BuildContext context,
  String spaceId,
  String roomId,
  String roomName, {
  VoidCallback? onHide,
}) => showFloatingPanel(
  context,
  RoutinesPanel(spaceId: spaceId, roomId: roomId, roomName: roomName, onHide: onHide),
  maxWidth: 760,
);

/// The filter tabs above the list, in display order.
const _filters = ['all', 'active', 'paused', 'done', 'failed'];

/// The routines of a room.
typedef RoutinesOf = ({String space, String room});

final routinesProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, RoutinesOf>((ref, of) {
  ref.follow(const {'routines'}, space: of.space);
  return ref.watch(buddyServiceProvider).fetchRoutines(of.space, roomId: of.room);
});

class RoutinesPanel extends ConsumerStatefulWidget {
  const RoutinesPanel({super.key, required this.spaceId, required this.roomId, required this.roomName, this.onHide});

  /// Puts the Routines entry away from the chat's menu until there is something new (null: it is not offered).
  final VoidCallback? onHide;
  final String spaceId;
  final String roomId;
  final String roomName;

  @override
  ConsumerState<RoutinesPanel> createState() => _RoutinesPanelState();
}

class _RoutinesPanelState extends ConsumerState<RoutinesPanel> {
  int _filter = 0;

  RoutinesOf get _of => (space: widget.spaceId, room: widget.roomId);

  /// As they were read last; the ones that are known stay while they are read
  /// again.
  List<Map<String, dynamic>> get _routines => ref.watch(routinesProvider(_of)).value ?? const [];

  Future<void> _refresh() async {
    ref.invalidate(routinesProvider(_of));
    try {
      await ref.read(routinesProvider(_of).future);
    } catch (_) {
      // The page says it.
    }
  }

  Future<void> _create() async {
    final result = await showAppForm<Map<String, dynamic>>(context, RoutineForm(space: widget.spaceId));
    if (result == null || !mounted) return;
    try {
      await ref
          .read(buddyServiceProvider)
          .createRoutine(
            widget.spaceId,
            roomId: widget.roomId,
            name: result['name'] as String? ?? '',
            type: result['type'] as String,
            target: result['target'] as String? ?? '',
            task: result['task'] as String,
            delaySec: (result['delay_sec'] as num?)?.toInt() ?? 0,
            intervalSec: (result['interval_sec'] as num?)?.toInt() ?? 0,
          );
      await _refresh();
    } catch (e) {
      say(appL10n.createFailed(errorText(e)));
    }
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final result = await showAppForm<Map<String, dynamic>>(context, RoutineForm(existing: r, space: widget.spaceId));
    if (result == null || !mounted) return;
    try {
      await ref
          .read(buddyServiceProvider)
          .updateRoutine(
            r['id'] as String? ?? '',
            name: result['name'] as String? ?? '',
            target: result['target'] as String? ?? '',
            task: result['task'] as String? ?? '',
            delaySec: (result['delay_sec'] as num?)?.toInt() ?? 0,
            intervalSec: (result['interval_sec'] as num?)?.toInt() ?? 0,
          );
      await _refresh();
    } catch (e) {
      say(appL10n.updateFailed(errorText(e)));
    }
  }

  Future<void> _toggle(Map<String, dynamic> r) async {
    final id = r['id'] as String? ?? '';
    final paused = statusOf(r) == 'paused';
    try {
      await ref.read(buddyServiceProvider).setRoutineStatus(id, !paused);
      await _refresh();
    } catch (e) {
      say(errorText(e));
    }
  }

  /// The workspace's agents a routine can hand its task to.
  Future<void> _delete(Map<String, dynamic> r) async {
    final confirmed = await askFirst(
      context,
      title: context.l10n.delete6("${r['name'] ?? 'routine'}"),
      text: context.l10n.itStopsFiringAndItsRun,
      action: context.l10n.delete2,
      forGood: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).deleteRoutine(r['id'] as String? ?? '');
      await _refresh();
    } catch (e) {
      say(appL10n.deleteFailed(errorText(e)));
    }
  }

  int _count(String filter) =>
      filter == 'all' ? _routines.length : _routines.where((r) => statusOf(r) == filter).length;

  List<Map<String, dynamic>> get _shown {
    final filter = _filters[_filter];
    if (filter == 'all') return _routines;
    return _routines.where((r) => statusOf(r) == filter).toList();
  }

  /// The active routine that fires next, if any.
  Map<String, dynamic>? get _dueSoon {
    Map<String, dynamic>? best;
    DateTime? bestAt;
    for (final r in _routines) {
      if (statusOf(r) != 'active') continue;
      final n = parseT(r['next_run_at']);
      if (n == null) continue;
      if (bestAt == null || n.isBefore(bestAt)) {
        best = r;
        bestAt = n;
      }
    }
    return best;
  }

  String _filterLabel(String filter) {
    final name = filter == 'all' ? context.l10n.all : statusName(context, filter);
    final n = _count(filter);
    return n > 0 ? '$name · $n' : name;
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final gutter = context.space(compact ? 16 : 26);
    final read = ref.watch(routinesProvider(_of));
    final loading = read.isLoading && !read.hasValue;
    final now = DateTime.now();
    final next = _dueSoon;
    final shown = _shown;
    final count = _routines.length;
    final hasRoutines = !loading && _routines.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, compact ? context.space(8) : context.space(22), gutter, 0),
      child: SheetBody(
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(
              title: context.l10n.routines,
              subtitle: context.l10n.scheduledTask(widget.roomName, count, count == 1 ? '' : 's'),
              onClose: () => Navigator.pop(context),
              actions: [
                RoundAction(icon: AppIcons.refreshCw, tooltip: context.l10n.refresh, onPressed: _refresh),
                if (widget.onHide != null)
                  RoundAction(
                    icon: AppIcons.eyeOff,
                    tooltip: context.l10n.hideRoutines,
                    onPressed: () {
                      widget.onHide!();
                      Navigator.pop(context);
                    },
                  ),
                if (hasRoutines)
                  RoundAction(icon: AppIcons.plus, tooltip: context.l10n.newRoutine, onPressed: _create, primary: true),
              ],
            ),
            SizedBox(height: context.space(14)),
            if (hasRoutines)
              SegmentedTabBar(
                alignment: AlignmentDirectional.centerStart,
                compact: compact,
                width: 620,
                selectedIndex: _filter,
                onTap: (i) => setState(() => _filter = i),
                labels: [for (final f in _filters) _filterLabel(f)],
              ),
            SizedBox(height: context.space(8)),
          ],
        ),
        body: loading
            ? const SkeletonList(item: SkeletonCard(mediaHeight: 0), spacing: 10)
            : !read.hasValue
            ? Center(child: SettingsError(errorText(read.error!), onRetry: _refresh))
            : _routines.isEmpty
            ? NothingHere(
                icon: AppIcons.clock,
                title: context.l10n.noRoutinesYet,
                text: context.l10n.scheduleADelayedOrPeriodicTask,
                below: FilledButton(onPressed: _create, child: Text(context.l10n.createFirstRoutine)),
              )
            : shown.isEmpty
            ? PanelEmpty(
                icon: AppIcons.clock,
                title: context.l10n.noRoutines(_filters[_filter]),
                message: context.l10n.routinesShowUpHereWhenThey(_filters[_filter]),
              )
            : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: context.insets(const EdgeInsets.only(top: 4, bottom: 24)),
                  children: [
                    ListCard(
                      children: [
                        for (final r in shown)
                          RoutineRow(
                            routine: r,
                            now: now,
                            onEdit: () => _edit(r),
                            onToggle: () => _toggle(r),
                            onDelete: () => _delete(r),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
        bottom: next == null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: context.insets(const EdgeInsets.only(top: 8, bottom: 12)),
                  child: _NextRunBanner(routine: next, now: now, onTap: () => _edit(next)),
                ),
              ),
      ),
    );
  }
}

/// The routine that runs next, at the end of the panel.
class _NextRunBanner extends StatelessWidget {
  const _NextRunBanner({required this.routine, required this.now, required this.onTap});
  final Map<String, dynamic> routine;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = routine['name'] as String? ?? '';
    final next = parseT(routine['next_run_at']);
    return SoftCard(
      wash: true,
      padding: EdgeInsets.zero,
      child: AppRow(
        title: name.isEmpty ? context.l10n.untitledRoutine : name,
        leading: const IconTile(AppIcons.bellRing),
        subtitle: Text(context.l10n.nextRun.trim(), style: AppRow.subtitleStyle(context)),
        end: Text(
          next == null ? '—' : fmtRel(next, now),
          style: TextStyle(
            fontSize: context.text.label,
            fontWeight: context.weight(700),
            color: context.palette.accentText,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
