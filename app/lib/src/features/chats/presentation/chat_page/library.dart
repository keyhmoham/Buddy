part of '../chat_page.dart';

/// Library.
mixin _ChatPageLibrary on _ChatPageBase {
  void _openLibrary() {
    if (_deskBeside) {
      setState(() => _libraryOpen = !_libraryOpen);
      return;
    }
    _scaffoldKey.currentState?.openDrawer();
  }

  Future<void> _addLibraryBot(Bot bot) async {
    if (chat.spaceId.isEmpty) return;
    try {
      await _model.service.addBotToSpace(chat.spaceId, bot.id);
      if (bot.kind == 'tool' && mounted) {
        await connectMcpToolIfNeeded(
          context,
          _model.service,
          botId: bot.id,
          spaceId: chat.spaceId,
          name: bot.name,
        );
      }
      await _model.loadAgents();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotAdd(e))),
      );
    }
  }

  Future<void> _removeLibraryBot(Bot bot) async {
    if (_model.isPeer(bot)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.theOtherParticipantCannotBeRemoved,
          ),
        ),
      );
      return;
    }
    if (chat.spaceId.isEmpty) return;
    try {
      await _model.removeBot(bot);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotRemove2(e))),
      );
    }
  }

  Future<void> _addLibraryApp() async {
    if (chat.spaceId.isEmpty) return;
    final added = await showAddApp(
      context,
      _model.service,
      spaceId: chat.spaceId,
    );
    if (added) await _model.loadAgents();
  }

  Future<void> _connectLibraryApp(Bot bot, bool reconnect) async {
    if (chat.spaceId.isEmpty) return;
    final connected = await connectMcpTool(
      context,
      _model.service,
      botId: bot.id,
      spaceId: chat.spaceId,
      name: bot.name,
      reconnect: reconnect,
    );
    if (connected && mounted) await _model.loadAgents();
  }

  void _openLibraryApp(Bot bot) {
    if (chat.spaceId.isEmpty) return;
    if (bot.isUnifiedTool) {
      _desk.open(bot.id, title: bot.name);
      if (_libraryOpen) setState(() => _libraryOpen = false);
      if (!_deskBeside) _selectSurface(0);
      return;
    }
  }

  Widget _library({bool card = false}) => DirectChatLibrary(
    title: chat.title,
    tab: _libraryTab,
    // Switching tab only changes what the drawer lists; it must stay open.
    onTab: (tab) => setState(() => _libraryTab = tab),
    dependencies: widget.dependencies,
    spaceId: chat.spaceId,
    roomId: chat.roomId,
    agents: _model.agents,
    apps: _model.apps,
    allBots: _model.allBots,
    onAddBot: _addLibraryBot,
    onRemoveBot: _removeLibraryBot,
    onAddApp: _addLibraryApp,
    onOpenApp: _openLibraryApp,
    appConnections: _model.connections,
    onConnectApp: _connectLibraryApp,
    card: card,
    probe: () => probeRoomLibrary(_model.service, chat.spaceId, chat.roomId),
  );
}
