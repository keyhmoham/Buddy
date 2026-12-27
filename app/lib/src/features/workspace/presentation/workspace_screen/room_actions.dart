part of '../workspace_screen.dart';

/// Room actions.
mixin _WorkspaceScreenRoomActions on _WorkspaceScreenBase {
  /// Does [run]; what goes wrong is told to the person and to the caller.
  @override
  Future<void> _tell(Future<void> Function() run, String Function(Object error) say) async {
    try {
      await run();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(say(e))));
      rethrow;
    }
  }

  /// Connects (or reconnects) the caller's own account to an app of the
  /// workspace that each person signs in to.
  @override
  Future<void> _connectApp(Bot bot, bool reconnect) async {
    final spaceId = _open.spaceId;
    if (spaceId.isEmpty) return;
    final connected = await connectMcpTool(
      context,
      ref.read(buddyServiceProvider),
      botId: bot.id,
      spaceId: spaceId,
      name: bot.name,
      reconnect: reconnect,
    );
    if (connected && mounted) await _does.loadSpaceBots();
  }

  @override
  Future<void> _addBotToWorkspace(Bot bot) async {
    final spaceId = _open.spaceId;
    if (spaceId.isEmpty) return;
    try {
      await _tell(() => _does.addBot(bot), context.l10n.addFailed);
    } catch (_) {
      return;
    }
    // A tool each person connects with their own account asks for it now,
    // as it is added, rather than failing at its first use.
    if (bot.kind == 'tool' && mounted) {
      await connectMcpToolIfNeeded(
        context,
        ref.read(buddyServiceProvider),
        botId: bot.id,
        spaceId: spaceId,
        name: bot.name,
      );
    }
  }

  @override
  Future<void> _addAppToWorkspace() async {
    final spaceId = _open.spaceId;
    if (spaceId.isEmpty) return;
    final added = await showAddApp(
      context,
      ref.read(buddyServiceProvider),
      spaceId: spaceId,
    );
    if (added && mounted) await _does.loadSpaceBots();
  }

  @override
  Future<void> _removeBotFromWorkspace(Bot bot) async {
    try {
      await _tell(() => _does.removeBot(bot), context.l10n.removeFailed);
    } catch (_) {
      // Told.
    }
  }

  @override
  Future<void> _createRoom() async {
    final room = await showAppDialog<NewRoom>(
      context: context,
      builder: (_) => const NewRoomDialog(),
    );
    if (room == null || !mounted) return;
    try {
      await _does.createRoom(
        name: room.name,
        purpose: room.purpose,
        icon: room.icon,
        color: room.color,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.createRoomFailed(e))));
    }
  }

  @override
  void openApp(Bot bot) {
    final spaceId = _open.spaceId;
    if (bot.isUnifiedTool && spaceId.isNotEmpty) {
      // On the desk, as a card window (its dock entry gathers it): a static
      // frontend runs in-app.
      deskController.open(bot.id, title: bot.name);
      if (_compact && _mobilePage != 0) {
        setState(() => _mobilePage = 0);
        if (mobilePages.hasClients)
          mobilePages.animateToPage(
            0,
            duration: context.motion(320),
            curve: Curves.easeOutCubic,
          );
      }
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => bot.isUnifiedTool
            // A tool, through its static or generated frontend, in this space.
            ? ToolScreen(
                bot: bot,
                spaceId: spaceId,
              )
            : AppFrontendScreen(
                bot: bot,
                spaceId: spaceId,
              ),
      ),
    );
  }

  /// Opens a workspace file: as a card window on the desk, or straight in
  /// a bottom sheet on a phone.
  @override
  void _openFile(String path) {
    final spaceId = _open.spaceId;
    if (spaceId.isEmpty) return;
    setState(() => _openFilePath = path);
    if (_compact) {
      showWorkspaceFileSheet(
        context,
        service: ref.read(buddyServiceProvider),
        spaceId: spaceId,
        path: path,
      );
      return;
    }
    deskController.openFile(path);
  }

  /// The space feed when the desktop layout is too narrow to dock it as a
  /// third pane (expanded windows).
  @override
  void _openSpaceFeed() {
    showFloatingPanel(
      context,
      SocialFeed(
        workspace: _open.name,
        spaceId: _open.spaceId,
        flat: true,
      ),
      maxWidth: 760,
      maxHeight: 820,
      barrierLabel: context.l10n.closeSpaceFeed,
    );
  }

  @override
  Future<void> switchWorkspace(String value, {String spaceId = ''}) async {
    if (workspaceMotion.isAnimating) return;
    final next = await _does.next(value, spaceId: spaceId);
    if (next == null || !mounted) return;
    await workspaceMotion.reverse();
    if (!mounted) return;
    widget.onWorkspaceChanged?.call(next.name);
    await _does.show(next);
    if (mounted) await workspaceMotion.forward();
  }
}
