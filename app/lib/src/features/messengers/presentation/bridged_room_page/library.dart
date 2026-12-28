part of '../bridged_room_page.dart';

/// Library.
mixin _BridgedRoomPageLibrary on _BridgedRoomPageBase {
  void _helpersChanged(String space) {
    if (!mounted) return;
    ref
      ..invalidate(spaceBotsProvider(space))
      ..invalidate(spaceConnectionsProvider(space));
  }

  Future<void> _addLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await ref.read(buddyServiceProvider).addBotToSpace(space, bot.id);
      if (bot.kind == 'tool' && mounted) {
        await connectMcpToolIfNeeded(context, botId: bot.id, spaceId: space, name: bot.name);
      }
      _helpersChanged(space);
    } catch (e) {
      say(appL10n.couldNotAdd(errorText(e)));
    }
  }

  Future<void> _removeLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await ref.read(buddyServiceProvider).removeBotFromSpace(space, bot.id);
      _helpersChanged(space);
    } catch (e) {
      say(appL10n.couldNotRemove2(errorText(e)));
    }
  }

  Future<void> _addLibraryApp() async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final added = await showAddApp(context, spaceId: space);
    if (added) _helpersChanged(space);
  }

  Future<void> _connectLibraryApp(Bot bot, bool reconnect) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final ok = await connectMcpTool(context, botId: bot.id, spaceId: space, name: bot.name, reconnect: reconnect);
    if (ok && mounted) _helpersChanged(space);
  }

  Widget _library(BridgedChat chat, {bool card = false}) => Consumer(
    builder: (context, ref, _) {
      final a = _agent;
      final helpers = _helpersIn(ref);
      return DirectChatLibrary(
        title: chat.title,
        tab: _libraryTab,
        // Switching tab only changes what the drawer lists; it must stay open.
        onTab: (t) => setState(() => _libraryTab = t),
        spaceId: a?.spaceId ?? '',
        roomId: a?.roomId ?? '',
        agents: helpers?.agents ?? const [],
        apps: helpers?.apps ?? const [],
        onAddBot: _addLibraryBot,
        onRemoveBot: _removeLibraryBot,
        onAddApp: _addLibraryApp,
        onOpenApp: (bot) {
          if (bot.isUnifiedTool) _shell.openApp(bot.id, bot.name);
        },
        appConnections: helpers?.connections ?? const {},
        onConnectApp: _connectLibraryApp,
        card: card,
        presence: isLocalChat(chat.id)
            ? roomLibraryProvider((space: a?.spaceId ?? '', room: a?.roomId ?? '', whole: false, agents: ''))
            : messengerLibraryProvider((api: widget.api, chat: chat.id)),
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
    },
  );
}
