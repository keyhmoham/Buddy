part of '../workspace_screen.dart';

/// Room actions.
mixin _WorkspaceScreenRoomActions on _WorkspaceScreenBase {
  /// Point the gadgets edge manager at this workspace: universal + space.
  void _attachGadgets() {
    if (!mounted) return;
    final id = session.spaceFor(session.workspace)?.id ?? '';
    if (id.isEmpty) return;
    GadgetsScope.maybeOf(context)?.attach(spaceId: id);
  }

  /// Connects (or reconnects) the caller's own account to an app of the
  /// workspace that each person signs in to.
  @override
  Future<void> _connectApp(Bot bot, bool reconnect) async {
    final sp = session.spaceFor(session.workspace);
    if (sp == null) return;
    final connected = await connectMcpTool(
      context,
      widget.dependencies.service,
      botId: bot.id,
      spaceId: sp.id,
      name: bot.name,
      reconnect: reconnect,
    );
    if (connected && mounted) await session.loadSpaceBots();
  }

  @override
  Future<void> _addBotToWorkspace(Bot bot) async {
    final sp = session.spaceFor(session.workspace);
    if (sp == null) return;
    final err = await session.addBotToWorkspace(bot);
    if (err != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    // A tool each person connects with their own account asks for it now,
    // as it is added, rather than failing at its first use.
    if (bot.kind == 'tool' && mounted) {
      await connectMcpToolIfNeeded(
        context,
        widget.dependencies.service,
        botId: bot.id,
        spaceId: sp.id,
        name: bot.name,
      );
    }
  }

  @override
  Future<void> _addAppToWorkspace() async {
    final sp = session.spaceFor(session.workspace);
    if (sp == null) return;
    final added = await showAddApp(
      context,
      widget.dependencies.service,
      spaceId: sp.id,
    );
    if (added && mounted) await session.loadSpaceBots();
  }

  @override
  Future<void> _removeBotFromWorkspace(Bot bot) async {
    final err = await session.removeBotFromWorkspace(bot);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Future<void> _sendRoomMessage(
    String body,
    List<String> mentions,
    List<String> attachments, {
    String replyTo = '',
  }) async {
    try {
      await session.sendRoomMessage(
        body,
        mentions,
        attachments,
        replyTo: replyTo,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.sendFailed(e))));
      }
      rethrow;
    }
  }

  // Changing, deleting and reporting a message of the open room, then
  // reloading it so the change shows at once.
  @override
  Future<void> _editRoomMessage(RoomMessage m, String body) async {
    try {
      await session.editRoomMessage(m, body);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.couldNotChangeIt(e))),
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> _deleteRoomMessage(RoomMessage m) async {
    try {
      await session.deleteRoomMessage(m);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.couldNotChangeIt(e))),
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> _reportRoomMessage(RoomMessage m) async {
    await reportToAdmins(
      context,
      widget.dependencies.service,
      spaceId: m.spaceId,
      roomId: m.roomId,
      messageId: m.id,
    );
  }

  @override
  Future<void> _createRoom() async {
    final room = await showAppDialog<NewRoom>(
      context: context,
      builder: (_) => const NewRoomDialog(),
    );
    if (room == null || !mounted) return;
    try {
      await session.createRoom(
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
    final spaceId = session.spaceFor(session.workspace)?.id ?? '';
    if (bot.isUnifiedTool && spaceId.isNotEmpty) {
      // On the desk, as a card window (its dock entry gathers it): a static
      // frontend runs in-app.
      session.deskController.open(bot.id, title: bot.name);
      if (_compact && session.mobilePage != 0) {
        session.setMobilePage(0);
        if (mobilePages.hasClients)
          mobilePages.animateToPage(
            0,
            duration: const Duration(milliseconds: 320),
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
                dependencies: widget.dependencies,
                bot: bot,
                spaceId: spaceId,
              )
            : AppFrontendScreen(
                dependencies: widget.dependencies,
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
    final spaceId = session.spaceFor(session.workspace)?.id ?? '';
    if (spaceId.isEmpty) return;
    session.setOpenFilePath(path);
    if (_compact) {
      showWorkspaceFileSheet(
        context,
        service: widget.dependencies.service,
        spaceId: spaceId,
        path: path,
      );
      return;
    }
    session.deskController.openFile(path);
  }

  @override
  void openRoom(String value) => session.openRoom(value);

  /// The space feed when the desktop layout is too narrow to dock it as a
  /// third pane (expanded windows).
  @override
  void _openSpaceFeed() {
    final spaceId = session.spaceFor(workspace)?.id ?? '';
    showFloatingPanel(
      context,
      SocialFeed(
        workspace: workspace,
        dependencies: widget.dependencies,
        spaceId: spaceId,
        flat: true,
      ),
      maxWidth: 760,
      maxHeight: 820,
      barrierLabel: context.l10n.closeSpaceFeed,
    );
  }

  @override
  void goHome() => session.goHome();

  @override
  Future<void> switchWorkspace(String value, {String spaceId = ''}) async {
    final same = spaceId.isNotEmpty
        ? spaceId == session.activeSpaceId
        : value == session.workspace;
    if (same || workspaceMotion.isAnimating) return;
    // Refresh the spaces list so a freshly created workspace resolves to its
    // id (otherwise the desk feed falls back to the global feed and hides the
    // composer because spaceFor() cannot find the new workspace).
    await session.refreshSpaces();
    if (!mounted) return;
    final stillSame = spaceId.isNotEmpty
        ? spaceId == session.activeSpaceId
        : value == session.workspace;
    if (stillSame) return;
    await workspaceMotion.reverse();
    if (!mounted) return;
    session.selectWorkspace(value, spaceId: spaceId);
    _attachGadgets();
    await session.loadRooms();
    await session.loadSpaceBots();
    session.attachDesk();
    await workspaceMotion.forward();
  }
}
