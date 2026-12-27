
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import 'routine_card.dart';
import 'routine_form_dialog.dart';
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
}) =>
    showFloatingPanel(
        context,
        RoutinesPanel(
          spaceId: spaceId,
          roomId: roomId,
          roomName: roomName,
          onHide: onHide,
        ),
        maxWidth: 760);

/// The filter tabs above the list, in display order.
const _filters = ['all', 'active', 'paused', 'done', 'failed'];

/// The routines of a room.
typedef RoutinesOf = ({String space, String room});

final routinesProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, RoutinesOf>((ref, of) {
      ref.follow(const {'routines'}, space: of.space);
      return ref
          .watch(buddyServiceProvider)
          .fetchRoutines(of.space, roomId: of.room);
    });

class RoutinesPanel extends ConsumerStatefulWidget {
  const RoutinesPanel({
    super.key,
    required this.spaceId,
    required this.roomId,
    required this.roomName,
    this.onHide,
  });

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
  List<Map<String, dynamic>> get _routines =>
      ref.watch(routinesProvider(_of)).value ?? const [];

  Future<void> _refresh() async {
    ref.invalidate(routinesProvider(_of));
    try {
      await ref.read(routinesProvider(_of).future);
    } catch (_) {
      // The page says it.
    }
  }

  Future<void> _create() async {
    final result = await showAppForm<Map<String, dynamic>>(
        context, RoutineFormDialog(agents: _agents()));
    if (result == null || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).createRoutine(widget.spaceId,
          roomId: widget.roomId,
          name: result['name'] as String? ?? '',
          type: result['type'] as String,
          target: result['target'] as String? ?? '',
          task: result['task'] as String,
          delaySec: (result['delay_sec'] as num?)?.toInt() ?? 0,
          intervalSec: (result['interval_sec'] as num?)?.toInt() ?? 0);
      await _refresh();
    } catch (e) {
      say(appL10n.createFailed(e));
    }
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final result = await showAppForm<Map<String, dynamic>>(
        context, RoutineFormDialog(existing: r, agents: _agents()));
    if (result == null || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).updateRoutine(r['id'] as String? ?? '',
          name: result['name'] as String? ?? '',
          target: result['target'] as String? ?? '',
          task: result['task'] as String? ?? '',
          delaySec: (result['delay_sec'] as num?)?.toInt() ?? 0,
          intervalSec: (result['interval_sec'] as num?)?.toInt() ?? 0);
      await _refresh();
    } catch (e) {
      say(appL10n.updateFailed(e));
    }
  }

  Future<void> _toggle(Map<String, dynamic> r) async {
    final id = r['id'] as String? ?? '';
    final paused = statusOf(r) == 'paused';
    try {
      await ref.read(buddyServiceProvider).setRoutineStatus(id, !paused);
      await _refresh();
    } catch (e) {
      say('${paused ? 'Resume' : 'Pause'} failed: $e');
    }
  }

  /// The workspace's agents a routine can hand its task to.
  Future<List<Bot>> _agents() async {
    try {
      final bots =
          await ref.read(spaceBotsProvider(widget.spaceId).future);
      return bots.where((b) => b.kind == 'agent').toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final confirmed = await confirmAppAction(context,
        icon: AppIcons.trash2,
        title: context.l10n.delete6("${r['name'] ?? 'routine'}"),
        message: context.l10n.itStopsFiringAndItsRun,
        action: context.l10n.delete2,
        destructive: true);
    if (!confirmed || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).deleteRoutine(r['id'] as String? ?? '');
      await _refresh();
    } catch (e) {
      say(appL10n.deleteFailed(e));
    }
  }

  int _count(String filter) => filter == 'all'
      ? _routines.length
      : _routines.where((r) => statusOf(r) == filter).length;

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

  String _filterLabel(String filter, ColorScheme scheme) {
    final name =
        filter == 'all' ? context.l10n.all : statusStyle(context, filter, scheme).$1;
    final n = _count(filter);
    return n > 0 ? '$name · $n' : name;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
      padding: EdgeInsets.fromLTRB(gutter, compact ? context.space(16) : context.space(22), gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PanelHeader(
          icon: AppIcons.clock,
          title: context.l10n.routines,
          subtitle:
              context.l10n.scheduledTask(widget.roomName, count, count == 1 ? '' : 's'),
          onClose: () => Navigator.pop(context),
          inlineActions: true,
          actions: [
            IconButton(
                tooltip: context.l10n.refresh,
                onPressed: _refresh,
                icon: const Icon(AppIcons.refreshCw)),
            if (widget.onHide != null)
              IconButton(
                  tooltip: context.l10n.hideRoutines,
                  onPressed: () {
                    widget.onHide!();
                    Navigator.pop(context);
                  },
                  icon: const Icon(AppIcons.eyeOff)),
            if (hasRoutines)
              IconButton.filled(
                  tooltip: context.l10n.newRoutine,
                  onPressed: _create,
                  icon: const Icon(AppIcons.plus)),
          ],
        ),
        SizedBox(height: context.space(14)),
        if (hasRoutines) SegmentedTabBar(
          alignment: AlignmentDirectional.centerStart,
          compact: compact,
          width: 620,
          selectedIndex: _filter,
          onTap: (i) => setState(() => _filter = i),
          labels: [for (final f in _filters) _filterLabel(f, scheme)],
          icons: const [
            AppIcons.inbox,
            AppIcons.zap,
            AppIcons.circlePause,
            AppIcons.circleCheck,
            AppIcons.circleAlert,
          ],
        ),
        SizedBox(height: context.space(8)),
        Expanded(
          child: loading
              ? const SkeletonList(
                  item: SkeletonCard(mediaHeight: 0), spacing: 10)
              : !read.hasValue
                  ? _Empty(
                      icon: AppIcons.cloudOff,
                      title: context.l10n.couldNotLoadRoutines,
                      body: '${read.error}',
                      action: FilledButton.icon(
                          onPressed: _refresh,
                          icon: Icon(AppIcons.refreshCw, size: context.iconSize(18)),
                          label: Text(context.l10n.retry)))
                  : _routines.isEmpty
                      ? _Empty(
                          icon: AppIcons.clock,
                          title: context.l10n.noRoutinesYet,
                          body:
                              context.l10n.scheduleADelayedOrPeriodicTask,
                          action: FilledButton.icon(
                              onPressed: _create,
                              icon: Icon(AppIcons.plus, size: context.iconSize(18)),
                              label: Text(context.l10n.createFirstRoutine)))
                      : shown.isEmpty
                          ? _Empty(
                              icon: statusStyle(
                                      context, _filters[_filter], scheme)
                                  .$3,
                              title: context.l10n.noRoutines(_filters[_filter]),
                              body: context.l10n.routinesShowUpHereWhenThey(_filters[_filter]))
                          : RefreshIndicator(
                              onRefresh: _refresh,
                              child: ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    context.insets(const EdgeInsets.only(top: 4, bottom: 24)),
                                itemCount: shown.length,
                                separatorBuilder: (_, _) =>
                                    SizedBox(height: context.space(8)),
                                itemBuilder: (context, i) => RoutineCard(
                                    routine: shown[i],
                                    now: now,
                                    onEdit: () => _edit(shown[i]),
                                    onToggle: () => _toggle(shown[i]),
                                    onDelete: () => _delete(shown[i])),
                              ),
                            ),
        ),
        if (next != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: context.insets(const EdgeInsets.only(top: 8, bottom: 12)),
              child: _NextRunBanner(
                  routine: next, now: now, onTap: () => _edit(next)),
            ),
          ),
      ]),
    );
  }
}

/// Tappable banner for the soonest upcoming run, styled like the messenger's
/// requests banner.
class _NextRunBanner extends StatelessWidget {
  const _NextRunBanner(
      {required this.routine, required this.now, required this.onTap});
  final Map<String, dynamic> routine;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = routine['name'] as String? ?? '';
    final next = parseT(routine['next_run_at']);
    return Material(
      color: ThemeRoles.selectedFill(context),
      shape: context.style.shape(AppShape.innerOf(context)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
          child: Row(children: [
            Icon(AppIcons.bellRing, color: scheme.primary),
            SizedBox(width: context.space(12)),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: context.l10n.nextRun),
                  TextSpan(
                      text: name.isEmpty ? context.l10n.untitledRoutine : name,
                      style: TextStyle(fontWeight: context.weight(700))),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(fontSize: context.text.label, fontWeight: context.weight(600)),
              ),
            ),
            SizedBox(width: context.space(8)),
            Text(next == null ? '—' : fmtRel(next, now),
                style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: context.weight(700),
                    color: scheme.primary)),
            SizedBox(width: context.space(4)),
            Icon(AppIcons.chevronForward, color: scheme.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// Centered empty / error state, matching the messenger panel's.
class _Empty extends StatelessWidget {
  const _Empty(
      {required this.icon,
      required this.title,
      required this.body,
      this.action});
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: context.insets(const EdgeInsets.all(32)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: ShapeDecoration(
                color: ThemeRoles.wellFill(context),
                shape: context.style.shapeOf(context.corners(AppShape.inner))),
            child: Icon(icon, size: context.iconSize(34), color: ThemeRoles.wellInk(context)),
          ),
          SizedBox(height: context.space(16)),
          Text(title,
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700))),
          SizedBox(height: context.space(6)),
          Text(body,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant)),
          if (action != null) ...[
            SizedBox(height: context.space(18)),
            action!,
          ],
        ]),
      ),
    );
  }
}
