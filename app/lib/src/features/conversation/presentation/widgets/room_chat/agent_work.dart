part of '../room_chat.dart';

/// Whether each room was last seen to have routines, so a chat opened again starts with its menu right.
final Map<String, int> _routinesSeen = {};

/// What the agents of the room are doing, and its routines.
mixin _RoomChatAgentWork on _RoomChatBase {
  String get _roomKey => '${widget.spaceId}/${widget.roomId}';

  /// Keeps the host's Routines entry in step with the room: asked once shortly after the chat opens (never before
  /// the messages), then now and then, and again whenever the agents finish something (they may have made one).
  void _followRoutines() {
    _routinesTimer?.cancel();
    _routinesTimer = null;
    _routinesFirst?.cancel();
    _routinesFirst = null;
    final chrome = widget.chrome;
    final service = widget.dependencies?.service;
    if (chrome == null || service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) return;
    chrome.roomKey = _roomKey;
    chrome.setPresence(routines: _routinesSeen[_roomKey] ?? 0, quiet: true);
    _routinesFirst = Timer(const Duration(seconds: 2), () {
      if (mounted) unawaited(_checkRoutines());
    });
    _routinesTimer = ActiveTimer.periodic(const Duration(seconds: 60), (_) => unawaited(_checkRoutines()));
  }

  Future<void> _checkRoutines() async {
    final chrome = widget.chrome;
    final service = widget.dependencies?.service;
    if (chrome == null || service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) return;
    final key = _roomKey;
    try {
      final list = await service.fetchRoutines(widget.spaceId, roomId: widget.roomId);
      _routinesSeen[key] = list.length;
      if (mounted && key == _roomKey) chrome.setPresence(routines: list.length);
    } catch (_) {
      // Keeps what it knew: a failed read must not make the entry vanish.
    }
  }

  void _followWork() {
    _work?.removeListener(_workChanged);
    _work?.dispose();
    _work = null;
    _wasBusy = false;
    widget.chrome?.setPresence(work: false, workStamp: 0, quiet: true);
    final service = widget.dependencies?.service;
    _followRoutines();
    if (service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) {
      return;
    }
    _work =
        RoomWorkController(
            service,
            spaceId: widget.spaceId,
            roomId: widget.roomId,
          )
          ..addListener(_workChanged)
          ..start();
  }

  void _workChanged() {
    if (!mounted) return;
    final w = _work;
    if (w != null) {
      widget.chrome?.setPresence(
        work: w.busy || w.history.isNotEmpty || w.failure != null || w.interrupted != null,
        workStamp: w.history.length * 2 + (w.busy ? 1 : 0),
      );
      // An agent that just finished may have set a routine up.
      if (_wasBusy && !w.busy) unawaited(_checkRoutines());
      _wasBusy = w.busy;
    }
    setState(() {});
  }

  /// Agents are on it in this room.
  @override
  bool get _busy => _work?.busy ?? false;

  @override
  Future<void> _stopWork() async {
    final work = _work;
    if (work == null) return;
    final error = await work.stopAll();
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
      await _work?.answer(q, answer);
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
    _work?.dismiss(failed.runId);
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
    final open = work == null
        ? null
        : () => unawaited(
            showRoomWork(
              context,
              work,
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
  bool _roomToolsFit(AppDependencies? deps, double width) {
    const avatar = 42 + 12, title = 110, tool = 44.0, action = 40.0;
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null &&
        deps != null;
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
  List<Widget> _roomTools(AppDependencies? deps, {required bool compact}) {
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null &&
        deps != null;
    final threadsLabel = widget.threadTitle.isEmpty
        ? context.l10n.threads
        : context.l10n.threadsIn(widget.threadTitle);
    Future<void> openThreads() async {
      final picked = await showRoomThreads(
        context,
        service: deps!.service,
        spaceId: widget.spaceId,
        roomId: widget.threadRoomId,
        currentId: widget.roomId,
      );
      if (picked != null && mounted) widget.onThread?.call(picked);
    }

    final openWork = _work == null
        ? null
        : () => showRoomWork(
            context,
            _work!,
            onRunAgain: widget.onSend == null ? null : _runAgain,
          );
    final openRoutines = deps == null
        ? null
        : () => showRoutinesSheet(
            context,
            deps,
            widget.spaceId,
            widget.roomId,
            widget.room,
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
              value: openRoutines ?? () {},
              enabled: openRoutines != null,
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
