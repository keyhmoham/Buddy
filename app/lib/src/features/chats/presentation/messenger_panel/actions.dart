part of '../messenger_panel.dart';

/// Actions.
mixin _ChatListActions on _ChatListBase {
  @override
  Future<void> _open(ChatSummary chat) async {
    // A messenger chat opens the way a direct chat does: in the pane beside the list where there
    // is one, else as its own full page above the tabs (never inside the Chats tab) or, in the
    // floating messenger on a wide screen, as the panel. It is never a project room.
    if (chat.isBridged) {
      final pick = widget.onSelect;
      if (pick != null) {
        pick(chat);
      } else {
        await showChat(context, widget.dependencies, chat);
      }
      return;
    }
    final select = widget.onSelect;
    if (select != null) {
      select(chat);
      return;
    }
    // A project's room, from the home chats list, opens that room in its
    // workspace. Direct chats, and rooms in the floating messenger, open here.
    final openRoom = widget.onOpenSpaceRoom;
    if (!chat.direct &&
        openRoom != null &&
        (chat.spaceId.isNotEmpty || chat.spaceName.isNotEmpty)) {
      openRoom(chat.spaceId, chat.spaceName, chat.roomName, chat.roomId);
      return;
    }
    await showChat(context, widget.dependencies, chat);
    if (mounted) unawaited(_load());
  }

  @override
  void _toggleSpace(String spaceId) {
    setState(() {
      if (!_openSpaces.add(spaceId)) _openSpaces.remove(spaceId);
    });
  }

  // Long-pressing a chat pins or unpins it (and deletes a direct chat for
  // the caller).
  @override
  Future<void> _chatMenu(
    ChatSummary chat, {
    Offset? at,
    BuildContext? anchor,
  }) async {
    final repo = widget.dependencies.messengers;
    final picked = await showAppPicker<String>(
      context: context,
      anchor: anchor,
      anchorPoint: at,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(chat.pinned ? AppIcons.pinFilled : AppIcons.pin),
              title: Text(
                chat.pinned ? context.l10n.unpin : context.l10n.pinToTop,
              ),
              onTap: () => Navigator.pop(context, 'pin'),
            ),
            ListTile(
              leading: Icon(chat.muted ? AppIcons.bellRing : AppIcons.bellOff),
              title: Text(
                chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat,
              ),
              onTap: () => Navigator.pop(context, 'mute'),
            ),
            if (chat.isBridged)
              ListTile(
                leading: const Icon(AppIcons.messageSquareCheck),
                title: Text(context.l10n.markAsRead),
                onTap: () => Navigator.pop(context, 'read'),
              ),
            if (chat.direct && !chat.isBridged)
              ListTile(
                leading: const Icon(AppIcons.trash2),
                title: Text(context.l10n.deleteChatForMe),
                onTap: () => Navigator.pop(context, 'clear'),
              ),
            SizedBox(height: context.space(8)),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    try {
      if (chat.isBridged) {
        // The node keeps the choice; the repository shows it at once and takes it back if the node refuses.
        if (picked == 'pin')
          await repo?.setChatPrefs(chat.roomId, pinned: !chat.pinned);
        if (picked == 'mute')
          await repo?.setChatPrefs(chat.roomId, muted: !chat.muted);
        if (picked == 'read') await repo?.markRead(chat.roomId);
        return;
      }
      if (picked == 'pin') {
        _patchNative(chat, pinned: !chat.pinned);
        if (chat.direct) {
          final peer = chat.peer?.id ?? chat.roomId;
          await _service.pinChat(peer, !chat.pinned);
        } else {
          await _service.pinProject(chat.spaceId, !chat.pinned);
        }
      } else if (picked == 'mute') {
        _patchNative(chat, muted: !chat.muted);
        final peer = chat.peer?.id ?? chat.roomId;
        await _service.notifyMute(
          space: chat.direct ? '' : chat.spaceId,
          peer: chat.direct ? peer : '',
          muted: !chat.muted,
        );
      } else {
        final peer = chat.peer?.id ?? chat.roomId;
        await _service.clearChat(peer);
      }
      await _load(force: true);
    } catch (e) {
      if (!mounted) return;
      // The row goes back to what the server has.
      unawaited(_load(force: true));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotChangeIt(e))));
    }
  }

  /// Shows a pin or mute on Decillion's own chat at once (the server is asked next); [_load] puts the server's answer back.
  void _patchNative(ChatSummary chat, {bool? pinned, bool? muted}) {
    if (!mounted) return;
    setState(() {
      _nativeGen++;
      _nativeSig = 0;
      _native = [
        for (final c in _native)
          if (c.key != chat.key)
            c
          else if (pinned == null)
            c.copyWith(muted: muted)
          else
            (pinned
                ? c.copyWith(pinnedAt: DateTime.now(), muted: muted)
                : c.copyWith(clearPin: true, muted: muted)),
      ];
    });
  }

  Future<void> _newChat() async {
    final picked = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => NewChatPage(dependencies: widget.dependencies),
      ),
    );
    if (picked == null || !mounted) return;
    // Someone on a connected messenger: the same list, a different way to start the chat.
    if (picked is NewChatPick) {
      final chat = await startNetworkChat(context, widget.dependencies, picked);
      if (chat != null && mounted) await _open(chat);
      return;
    }
    final peer = picked as String;
    try {
      final chat = await _service.openDirect(peer);
      if (!mounted) return;
      await _open(chat);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotStartChat(e))),
      );
    }
  }

  /// Makes the room the new-room-or-group page asked for, and opens it.
  /// The page closes first, so the room opens over the list and not over the form.
  Future<bool> _newSpaceNamed(
    String name,
    void Function(Workspace) made,
  ) async {
    try {
      made(await widget.dependencies.service.createSpace(name, ''));
      return true;
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.createFailed(e))));
      return false;
    }
  }

  Future<void> _openCreatedSpace(Workspace created) async {
    // Prefer id so the desk loads this project, not a name collision / home.
    final openRoom = widget.onOpenSpaceRoom;
    if (openRoom != null && created.id.isNotEmpty) {
      openRoom(created.id, created.name, '', '');
      return;
    }
    final open = widget.onOpenWorkspace;
    if (open != null) {
      open(created.name);
      return;
    }
    await _load();
  }

  Future<void> _composeMenu(BuildContext fabContext) async {
    final box = fabContext.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final overlay = Overlay.of(fabContext).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(
      box.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final picked = await showAppMenu<String>(
      context: fabContext,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'space',
          child: ListTile(
            dense: true,
            leading: const Icon(AppIcons.userRoundPlus),
            title: Text(context.l10n.newRoomOrGroup),
          ),
        ),
        PopupMenuItem(
          value: 'chat',
          child: ListTile(
            dense: true,
            leading: const Icon(AppIcons.compose),
            title: Text(context.l10n.newChat),
          ),
        ),
      ],
    );
    if (!mounted || picked == null) return;
    if (picked == 'space') {
      // One page for both: Decillion room first, then a group on each connected messenger that can make them.
      Workspace? room;
      // Without messengers there is nothing to choose: the room is made as before.
      if (widget.dependencies.messengers == null ||
          widget.dependencies.messengerApi == null) {
        room = await promptCreateWorkspace(context, widget.dependencies);
        if (room != null && mounted) await _openCreatedSpace(room);
        return;
      }
      final chat = await promptNewGroup(
        context,
        widget.dependencies,
        onCreateSpace: (name) => _newSpaceNamed(name, (w) => room = w),
      );
      if (!mounted) return;
      if (room != null) {
        await _openCreatedSpace(room!);
      } else if (chat != null) {
        await _open(chat);
      }
    } else if (picked == 'chat') {
      await _newChat();
    }
  }
}
