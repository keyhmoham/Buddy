part of '../workspace_screen.dart';

/// Space under the floating app bar reserved for the Desk / Feed|Chat tabs.
const _mobileTabsInset = 62.0;

/// Layouts.
mixin _WorkspaceScreenLayouts on _WorkspaceScreenBase {
  /// The rooms, agents and apps library. [floating] draws it as the card
  /// that opens from the desktop bar; the phone drawer keeps it flat.
  Widget _libraryPanel({required bool floating}) {
    void close() {
      if (floating) {
        setState(() => _libraryOpen = false);
      } else {
        Navigator.pop(context);
      }
    }

    final OpenWorkspace(:spaceId, :roomId, :bots, :spaceBots, name: workspace) = _open;
    Widget panel(Set<int>? present) => ThemeSlotHost(
      slot: FeatureSlots.workspaceRail,
      child: ThemeSlotHost(
        slot: ThemeChromeSlots.workspaceRail,
        child: LibraryPanel(
          present: present,
          room: _open.room,
          workspace: workspace,
          rooms: _open.roomNames,
          bots: bots,
          spaceBots: spaceBots,
          allBots: bots,
          tab: _libraryTab,
          flat: !floating,
          onOpenSettings: _open.space == null
              ? null
              : () {
                  close();
                  _openSpaceProfile();
                },
          spaceId: spaceId,
          roomId: roomId,
          fileRevision: _open.filesChanged,
          onTab: (tab) => setState(() => _libraryTab = tab),
          onOpenApp: (bot) {
            close();
            openApp(bot);
          },
          onOpenFile: (path) {
            close();
            _openFile(path);
          },
          openFilePath: _openFilePath,
          onCreateRoom: () {
            close();
            _createRoom();
          },
          onSearch: () {
            close();
            _search(context);
          },
          onAddBot: _addBotToWorkspace,
          onRemoveBot: _removeBotFromWorkspace,
          onAddApp: _addAppToWorkspace,
          appConnections: _open.connections,
          onConnectApp: _connectApp,
          openRoom: (value) {
            close();
            _does.openRoom(value);
          },
        ),
      ),
    );
    // Links, GIFs, Media, Audio and Previews are on the rail once the space has something for them.
    if (spaceId.isEmpty) return panel(null);
    return LibraryPresence(
      probeKey: 'ws/$spaceId/${roomId}',
      probe: () => probeRoomLibrary(
        ref.read(buddyServiceProvider),
        spaceId,
        roomId,
        previews: true,
        memory: true,
        memoryAgents: [
          for (final b in spaceBots)
            if (b.isAgent) b.name,
        ],
      ),
      builder: (context, present) => panel(present),
    );
  }

  /// The open room.
  Widget _conversation({double topContentInset = 0}) {
    final open = _open, at = open.talk!;
    final provider = conversationProvider(at);
    final talk = ref.watch(provider), does = ref.read(provider.notifier);
    return PlaceAccent(
      ColorProps.chat,
      child: RoomChat(
        key: ValueKey(at.chat.key),
        room: at.chat.roomName,
        messages: talk.page.messages,
        working: talk.page.working,
        workingDetail: talk.page.workingDetail,
        typing: talk.page.typing,
        onTyping: does.typing,
        loading: talk.waiting,
        me: ref.watch(accountIdProvider),
        spaceId: open.spaceId,
        roomId: talk.roomId,
        suggestions: open.space?.home ?? false,
        threadRoomId: open.roomId,
        threadTitle: talk.thread?.title ?? '',
        onThread: (thread) {
          does.openThread(thread);
          _does.threadOpened(thread);
        },
        chrome: _chrome,
        showListHeader: false,
        mentionable: [...open.spaceBots.where((b) => b.isAgent)],
        onSend: (body, mentions, attachments, {replyTo = ''}) => _tell(
          () => does.send(body, mentions, attachments, replyTo: replyTo),
          context.l10n.sendFailed,
        ),
        onEdit: (m, body) => _tell(() => does.edit(m, body), context.l10n.couldNotChangeIt),
        onDelete: (m) => _tell(() => does.delete(m), context.l10n.couldNotChangeIt),
        onReport: (m) => reportToAdmins(
          context,
          ref.read(buddyServiceProvider),
          spaceId: m.spaceId,
          roomId: m.roomId,
          messageId: m.id,
        ),
        canModerate: open.space?.canManage ?? false,
        hasMore: talk.page.hasMore,
        loadingOlder: talk.loadingOlder,
        onLoadOlder: does.loadOlder,
        flat: true,
        topContentInset: topContentInset,
      ),
    );
  }

  Widget _mobile({required double appBarInset}) {
    final OpenWorkspace(:room, :spaceId, :roomId, name: workspace) = _open;
    // The Desk tab is there only while something is on the desk; until then the chat is all there is.
    final withDesk = _hasDesk;
    final contentInset = appBarInset + (withDesk ? _mobileTabsInset : 0);
    final chatPage = KeyedSubtree(
      key: _chatKeyFor('m'),
      child: room == null
          ? SocialFeed(
              key: ValueKey(
                'space-feed-m-${spaceId.isEmpty ? workspace : spaceId}',
              ),
              workspace: workspace,
              flat: true,
              topContentInset: contentInset,
              spaceId: spaceId,
            )
          : _conversation(topContentInset: contentInset),
    );
    return Stack(
      children: [
        if (!withDesk) Positioned.fill(child: chatPage),
        if (withDesk)
          Positioned.fill(
            child: ListenableBuilder(
              listenable: DeskBoardMode.listenable,
              builder: (context, _) => PageView(
                controller: mobilePages,
                onPageChanged: (page) => setState(() => _mobilePage = page),
                // The whiteboard takes one-finger drags (to select, draw, move),
                // so on its page a sideways drag does not turn the page; the
                // Desk / Chat tabs still do.
                physics:
                    _mobilePage == 0 &&
                        DeskBoardMode.on &&
                        DeskBoardMode.narrow(MediaQuery.sizeOf(context).width)
                    ? const NeverScrollableScrollPhysics()
                    : null,
                children: [
                  CenterDesk(
                    workspace: workspace,
                    room: room,
                    pointer: pointer,
                    controller: deskController,
                    spaceId: spaceId,
                    roomId: roomId,
                    topContentInset: contentInset,
                  ),
                  chatPage,
                ],
              ),
            ),
          ),
        if (withDesk)
          Positioned(
            top: appBarInset + 5,
            left: 0,
            right: 0,
            child: Center(
              child: MobileTabs(
                selected: _mobilePage,
                room: room,
                onSelect: (value) {
                  setState(() => _mobilePage = value);
                  mobilePages.animateToPage(
                    value,
                    duration: context.motion(320),
                    curve: Curves.easeOutCubic,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
