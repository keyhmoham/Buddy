part of '../room_chat.dart';

/// What the agents of the room are doing, and its routines.
mixin _RoomChatAgentWork on _RoomChatBase {
  /// What the agents do here; null in a chat without a room.
  RoomWorkNotifier? get _workDoes => switch (_workPlace) {
    null => null,
    final place => ref.read(roomWorkProvider(place).notifier),
  };

  /// Follows the work and the routines of the room on screen, for this page
  /// and for the menu of its host.
  void _followWork() {
    _workHeard?.close();
    _routinesHeard?.close();
    _work = null;
    final chrome = widget.chrome?..setPresence(work: false, workStamp: 0, quiet: true);
    final place = _workPlace = widget.spaceId.isEmpty || widget.roomId.isEmpty
        ? null
        : (space: widget.spaceId, room: widget.roomId);
    if (place == null) return;
    final heard = _workHeard = ref.listenManual(roomWorkProvider(place), (_, now) => _workChanged(now));
    _work = heard.read();
    if (chrome == null) return;
    final routines = _routinesHeard = ref.listenManual(
      roomRoutinesProvider(place),
      (_, count) => chrome.setPresence(routines: count),
    );
    chrome
      ..roomKey = '${place.space}/${place.room}'
      ..setPresence(routines: routines.read(), quiet: true);
  }

  void _workChanged(RoomWork now) {
    setState(() => _work = now);
    widget.chrome?.setPresence(
      work: now.busy || now.history.isNotEmpty || now.failure != null || now.interrupted != null,
      workStamp: now.history.length * 2 + (now.busy ? 1 : 0),
    );
  }

  /// Agents are on it in this room.
  @override
  bool get _busy => _work?.busy ?? false;

  @override
  Future<void> _stopWork() async {
    final error = await _workDoes?.stopAll();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.someWorkCouldNotBeStopped,
          ),
        ),
      );
    }
  }

  @override
  Future<void> _answer(AgentQuestion q, String answer) async {
    try {
      await _workDoes?.answer(q, answer);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotAnswer(e))));
      }
    }
  }

  /// Sends a failed run's prompt to its agent again.
  @override
  Future<void> _runAgain(WorkEntry failed) async {
    _workDoes?.dismiss(failed.runId);
    try {
      await widget.onSend?.call(failed.prompt, [
        failed.botId,
      ], const <String>[]);
    } catch (_) {
      // The parent reports the error.
    }
  }

  /// The one place the room's work shows: below the last message, who is
  /// working and on what (or the answer being written), and how much waits.
  Widget? _workingIndicator() {
    final work = _work;
    final waiting = work?.queued.length ?? 0;
    final draft = work?.drafting;
    final task = (work?.running ?? const <WorkRun>[]).firstOrNull?.prompt ?? '';
    final place = _workPlace;
    final open = place == null
        ? null
        : () => unawaited(
            showRoomWork(
              context,
              place,
              onRunAgain: widget.onSend == null ? null : _runAgain,
              onHide: widget.chrome?.hideWork,
            ),
          );
    if (draft != null) {
      return WorkingIndicator(
        task: task,
        onOpen: open,
        agent: draft.agent,
        draft: draft.draft,
        waiting: waiting,
      );
    }
    final activity = work?.activity ?? const <LiveActivity>[];
    if (activity.isNotEmpty) {
      return WorkingIndicator(
        task: task,
        onOpen: open,
        agent: activity.first.agent,
        detail: activity.first.detail,
        waiting: waiting,
      );
    }
    final running = work?.running ?? const <WorkRun>[];
    if (running.isNotEmpty) {
      return WorkingIndicator(
        task: task,
        onOpen: open,
        agent: running.first.botName,
        detail: widget.workingDetail,
        waiting: waiting,
      );
    }
    if (waiting > 0) {
      return WorkingIndicator(
        task: work!.queued.first.prompt,
        onOpen: open,
        agent: work.queued.first.botName,
        detail: context.l10n.waitingToStart,
        waiting: waiting - 1,
      );
    }
    if (widget.working.isNotEmpty) {
      return WorkingIndicator(
        task: task,
        onOpen: open,
        agent: widget.working,
        detail: widget.workingDetail,
      );
    }
    return null;
  }

  /// Whether the header's [width] holds its avatar, a readable title, the
  /// room tools as buttons and the host's actions; when not, the tools fold
  /// into one menu.
  @override
  bool _roomToolsFit(double width) {
    const avatar = 42 + 12, title = 110, tool = 44.0, action = 40.0;
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null;
    final needed =
        avatar +
        title +
        (widget.leading != null ? 44 : 0) +
        tool * (threads ? 3 : 2) +
        action * widget.headerActions.length;
    return width >= needed;
  }

  /// The room's own header tools: its threads, the agents' work and its
  /// routines. A narrow header (a phone) folds them into one menu, so the
  /// title keeps its room and nothing runs past the edge.
  @override
  List<Widget> _roomTools({required bool compact}) {
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null;
    final threadsLabel = widget.threadTitle.isEmpty
        ? context.l10n.threads
        : context.l10n.threadsIn(widget.threadTitle);
    Future<void> openThreads() async {
      final picked = await showRoomThreads(
        context,
        service: ref.read(buddyServiceProvider),
        spaceId: widget.spaceId,
        roomId: widget.threadRoomId,
        currentId: widget.roomId,
      );
      if (picked != null && mounted) widget.onThread?.call(picked);
    }

    final place = _workPlace;
    final openWork = place == null
        ? null
        : () => showRoomWork(
            context,
            place,
            onRunAgain: widget.onSend == null ? null : _runAgain,
          );
    void openRoutines() => unawaited(
      showRoutinesSheet(context, widget.spaceId, widget.roomId, widget.room),
    );

    if (compact) {
      return [
        PopupMenuButton<VoidCallback>(
          tooltip: context.l10n.roomActions,
          icon: Icon(AppIcons.moreHorizontal, size: context.iconSize(20)),
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            if (threads)
              PopupMenuItem(
                value: () => unawaited(openThreads()),
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(AppIcons.messagesSquare, size: context.iconSize(18)),
                  title: Text(threadsLabel),
                ),
              ),
            PopupMenuItem(
              value: openWork ?? () {},
              enabled: openWork != null,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(AppIcons.history, size: context.iconSize(18)),
                title: Text(context.l10n.work),
              ),
            ),
            PopupMenuItem(
              value: openRoutines,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(AppIcons.clock, size: context.iconSize(18)),
                title: Text(context.l10n.routines),
              ),
            ),
          ],
        ),
      ];
    }
    return [
      if (threads) ...[
        IconButton.filledTonal(
          tooltip: threadsLabel,
          visualDensity: VisualDensity.compact,
          isSelected: widget.threadTitle.isNotEmpty,
          onPressed: openThreads,
          icon: Icon(AppIcons.messagesSquare, size: context.iconSize(18)),
          selectedIcon: Icon(AppIcons.messagesSquare, size: context.iconSize(18)),
        ),
        SizedBox(width: context.space(4)),
      ],
      IconButton.filledTonal(
        tooltip: context.l10n.work,
        visualDensity: VisualDensity.compact,
        onPressed: openWork,
        icon: Icon(AppIcons.history, size: context.iconSize(18)),
      ),
      SizedBox(width: context.space(4)),
      IconButton.filledTonal(
        tooltip: context.l10n.routines,
        visualDensity: VisualDensity.compact,
        onPressed: openRoutines,
        icon: Icon(AppIcons.clock, size: context.iconSize(18)),
      ),
    ];
  }
}
