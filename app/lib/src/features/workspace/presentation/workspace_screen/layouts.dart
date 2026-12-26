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

    final spaceId = session.spaceFor(workspace)?.id ?? '';
    Widget panel(Set<int>? present) => ThemeSlotHost(
      slot: FeatureSlots.workspaceRail,
      child: ThemeSlotHost(
        slot: ThemeChromeSlots.workspaceRail,
        child: LibraryPanel(
          present: present,
          room: room,
          workspace: workspace,
          rooms: rooms,
          bots: bots,
          spaceBots: spaceBots,
          allBots: bots,
          tab: libraryTab,
          flat: !floating,
          onOpenSettings: session.spaceFor(workspace) == null
              ? null
              : () {
                  close();
                  _openSpaceSettings();
                },
          dependencies: widget.dependencies,
          spaceId: session.spaceFor(workspace)?.id ?? '',
          roomId: session.currentRoomId,
          fileRevision: session.fileRevision,
          onTab: session.setLibraryTab,
          onOpenApp: (bot) {
            close();
            openApp(bot);
          },
          onOpenFile: (path) {
            close();
            _openFile(path);
          },
          openFilePath: session.openFilePath,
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
          appConnections: session.currentAppConnections,
          onConnectApp: _connectApp,
          openRoom: (value) {
            close();
            openRoom(value);
          },
        ),
      ),
    );
    // Links, GIFs, Media, Audio and Previews are on the rail once the space has something for them.
    if (spaceId.isEmpty) return panel(null);
    return LibraryPresence(
      probeKey: 'ws/$spaceId/${session.currentRoomId}',
      probe: () => probeRoomLibrary(
        widget.dependencies.service,
        spaceId,
        session.currentRoomId,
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

  Widget _mobile({required double appBarInset}) {
    // The Desk tab is there only while something is on the desk; until then the chat is all there is.
    final withDesk = _hasDesk;
    final contentInset = appBarInset + (withDesk ? _mobileTabsInset : 0);
    final chatPage = KeyedSubtree(
      key: _chatKeyFor('m'),
      child: room == null
          ? SocialFeed(
              key: ValueKey(
                'space-feed-m-${session.spaceFor(workspace)?.id ?? workspace}',
              ),
              workspace: workspace,
              flat: true,
              topContentInset: contentInset,
              dependencies: widget.dependencies,
              spaceId: session.spaceFor(workspace)?.id ?? '',
            )
          : PlaceAccent(ColorProps.chat, child: RoomChat(
              key: ValueKey(
                '${session.spaceFor(workspace)?.id}/${session.currentRoomId}',
              ),
              room: room!,
              messages: chatMessages,
              working: session.workingAgent,
              workingDetail: session.workingDetail,
              me:
                  widget.dependencies.sessionController.session?.accountId ??
                  '',
              dependencies: widget.dependencies,
              spaceId: session.spaceFor(workspace)?.id ?? '',
              roomId: session.chatRoomId,
              suggestions: session.spaceFor(workspace)?.home ?? false,
              threadRoomId: session.currentRoomId,
              threadTitle:
                  session.roomThreads[session.currentRoomId]?.title ?? '',
              onThread: session.switchThread,
              chrome: _chrome,
              showListHeader: false,
              mentionable: spaceBots.where((b) => b.isAgent).toList(),
              onSend: _sendRoomMessage,
              onEdit: _editRoomMessage,
              onDelete: _deleteRoomMessage,
              onReport: _reportRoomMessage,
              canModerate: session.canManageTasks,
              hasMore: chatHasMore,
              loadingOlder: chatLoadingOlder,
              onLoadOlder: session.loadOlderRoomMessages,
              flat: true,
              topContentInset: contentInset,
            )),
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
                onPageChanged: session.setMobilePage,
                // The whiteboard takes one-finger drags (to select, draw, move),
                // so on its page a sideways drag does not turn the page; the
                // Desk / Chat tabs still do.
                physics:
                    mobilePage == 0 &&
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
                    dependencies: widget.dependencies,
                    spaceId: session.spaceFor(workspace)?.id ?? '',
                    roomId: session.currentRoomId,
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
                selected: mobilePage,
                room: room,
                onSelect: (value) {
                  session.setMobilePage(value);
                  mobilePages.animateToPage(
                    value,
                    duration: const Duration(milliseconds: 320),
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
