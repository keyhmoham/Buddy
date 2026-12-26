part of '../bridged_room_page.dart';

/// Library.
mixin _BridgedRoomPageLibrary on _BridgedRoomPageBase {
  @override
  Future<void> _loadLibrary(String spaceId) async {
    final service = widget.dependencies.service;
    try {
      final bots = await service.fetchSpaceBots(spaceId);
      var all = const <Bot>[];
      var connections = const <String, ({String auth, bool connected, String name})>{};
      try {
        all = await service.fetchBots();
      } catch (_) {}
      try {
        connections = await service.toolConnections(spaceId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _apps = [for (final b in bots) if (b.isTool && !b.isSandbox) b];
        _allBots = all;
        _connections = connections;
      });
    } catch (_) {}
  }

  Future<void> _reloadLibrary() async {
    final a = _agent;
    if (a == null || !a.hasDesk) return;
    await _loadMentionable(a.spaceId);
    await _loadLibrary(a.spaceId);
  }

  Future<void> _addLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await widget.dependencies.service.addBotToSpace(space, bot.id);
      if (bot.kind == 'tool' && mounted) {
        await connectMcpToolIfNeeded(context, widget.dependencies.service, botId: bot.id, spaceId: space, name: bot.name);
      }
      await _reloadLibrary();
    } catch (e) {
      _snack(context.l10n.couldNotAdd(e));
    }
  }

  Future<void> _removeLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await widget.dependencies.service.removeBotFromSpace(space, bot.id);
      await _reloadLibrary();
    } catch (e) {
      _snack(context.l10n.couldNotRemove2(e));
    }
  }

  Future<void> _addLibraryApp() async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final added = await showAddApp(context, widget.dependencies.service, spaceId: space);
    if (added) await _reloadLibrary();
  }

  Future<void> _connectLibraryApp(Bot bot, bool reconnect) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final ok = await connectMcpTool(context, widget.dependencies.service, botId: bot.id, spaceId: space, name: bot.name, reconnect: reconnect);
    if (ok && mounted) await _reloadLibrary();
  }

  Widget _library(BridgedChat chat, {bool card = false}) {
    final a = _agent;
    return DirectChatLibrary(
      title: chat.title,
      tab: _libraryTab,
      // Switching tab only changes what the drawer lists; it must stay open.
      onTab: (t) => setState(() => _libraryTab = t),
      dependencies: widget.dependencies,
      spaceId: a?.spaceId ?? '',
      roomId: a?.roomId ?? '',
      agents: _mentionable,
      apps: _apps,
      allBots: _allBots,
      onAddBot: _addLibraryBot,
      onRemoveBot: _removeLibraryBot,
      onAddApp: _addLibraryApp,
      onOpenApp: (bot) {
        if (bot.isUnifiedTool) _shell.openApp(bot.id, bot.name);
      },
      appConnections: _connections,
      onConnectApp: _connectLibraryApp,
      card: card,
      probe: isLocalChat(chat.id)
          ? () => probeRoomLibrary(widget.dependencies.service, a?.spaceId ?? '', a?.roomId ?? '')
          : () => probeMessengerLibrary(widget.api, chat.id),
      // A messenger chat's media is read from its network, not from the Decillion room's files.
      mediaBuilder: isLocalChat(chat.id)
          ? null
          : (context, tab) => ChatMediaList(
              key: ValueKey('${chat.id}-$tab'),
              api: widget.api,
              chat: chat,
              kinds: _mediaKinds[tab] ?? const ['media'],
            ),
    );
  }
}
