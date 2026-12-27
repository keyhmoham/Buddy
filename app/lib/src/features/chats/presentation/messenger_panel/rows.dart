part of '../messenger_panel.dart';

/// Rows.
mixin _ChatListRows on _ChatListBase {
  /// The messengers to pick one of, under the Messengers tab once there are two.
  Widget? _networkFilter() {
    final badges = [
      for (final b in _d.badges)
        if (b.id != decillionNetwork) b,
    ];
    final shown = _filter == ChatFilter.messengers && badges.length > 1;
    // A messenger that has gone (disconnected, or its chats left) cannot stay
    // picked, and neither can one behind another tab.
    if (_network != null && (!shown || !badges.any((b) => b.id == _network))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _network != null) setState(() => _network = null);
      });
    }
    if (!shown) return null;
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 4)),
      child: ChoiceChips(
        key: const ValueKey('network-badges'),
        labels: [context.l10n.all, for (final b in badges) b.name],
        selected: badges.indexWhere((b) => b.id == _network) + 1,
        onSelected: (i) =>
            setState(() => _network = i == 0 ? null : badges[i - 1].id),
      ),
    );
  }

  Widget _rowFor(ChatEntry entry, bool dense, {bool grouped = false}) {
    final Object sig;
    if (entry is DirectEntry) {
      final agent = _chats.agentOf(entry.chat);
      sig = (
        entry.chat.signature,
        _me,
        dense,
        grouped,
        agent == null
            ? 0
            : Object.hash(
                agent.id,
                agent.name,
                agent.avatar,
                agent.accountId,
                agent.status,
                agent.vmType,
                agent.ownerId,
              ),
      );
    } else {
      final space = entry as SpaceEntry;
      sig = (
        Object.hashAll([for (final r in space.rooms) r.signature]),
        _me,
        dense,
        grouped,
        _openSpaces.contains(space.spaceId),
        _chats.agents,
        Theme.of(context).colorScheme.primary,
        AppShape.innerOf(context),
      );
    }
    final key = entry.cacheKey;
    final hit = _rows[key];
    if (hit != null && hit.sig == sig) return hit.widget;
    final built = KeyedSubtree(
      key: ValueKey(key),
      child: _entryTile(entry, dense, grouped: grouped),
    );
    _rows[key] = (sig: sig, widget: built);
    return built;
  }

  /// Placeholder for a list that is loading, failed, or empty. [expand] fills
  /// the rail under a fixed header; otherwise the block sits in the page scroll.
  Widget _listPlaceholder(List<ChatEntry> shown, {required bool expand}) {
    if (_chats.loading) {
      if (expand) return const SkeletonList();
      return Column(
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) SizedBox(height: context.space(4)),
            const SkeletonListTile(),
          ],
        ],
      );
    }
    final Widget message;
    if (_chats.error case final error?) {
      message = NothingHere(
        icon: AppIcons.warning,
        title: context.l10n.couldNotLoadChats,
        text: error,
      );
    } else {
      final rooms = _filter == ChatFilter.rooms;
      message = NothingHere(
        icon: _query.isNotEmpty ? AppIcons.search : AppIcons.chat,
        title: _query.isNotEmpty
            ? context.l10n.noMatchingChats
            : rooms
            ? context.l10n.noRoomsYet2
            : context.l10n.noChatsYet,
        text: _query.isNotEmpty
            ? ''
            : rooms
            ? context.l10n.projectsYouBelongToShowUp
            : context.l10n.startOneWithAPersonOr,
      );
    }
    return expand
        ? Center(child: SingleChildScrollView(child: message))
        : message;
  }

  /// A slim line under the header while a connected messenger's chats are still being read in:
  /// "Syncing WhatsApp · 34 chats". Gone as soon as every list has settled.
  Widget? _syncNotice() {
    final repo = ref.read(messengersProvider);
    if (repo == null || repo.available != true || !repo.anySyncing) return null;
    final names = <String>[];
    var chats = 0;
    for (final p in repo.connectedPlatforms) {
      if (!repo.isSyncing(p.id)) continue;
      names.add(p.name);
      chats += repo.syncState[p.id]?.chats ?? 0;
    }
    if (names.isEmpty) return null;
    final label = chats <= 0
        ? context.l10n.syncingNamesNoCount(names.join(', '))
        : chats == 1
        ? context.l10n.syncingNamesOneChat(names.join(', '))
        : context.l10n.syncingNamesChats(
            names.join(', '),
            localDigits(context, '$chats'),
          );
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('messenger-sync-notice'),
      padding: context.insets(const EdgeInsets.only(top: 8, bottom: 4)),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _entryTile(ChatEntry entry, bool dense, {bool grouped = false}) {
    if (entry is DirectEntry) {
      final chat = entry.chat;
      return ChatTile(
        chat: chat,
        me: _me,
        agent: _chats.agentOf(chat),
        dense: dense,
        grouped: grouped,
        onTap: () => _open(chat),
        onMenu: (at, anchor) => _chatMenu(chat, at: at, anchor: anchor),
      );
    }
    final space = entry as SpaceEntry;
    final open = _openSpaces.contains(space.spaceId);
    return AnimatedContainer(
      duration: context.motion(220),
      curve: context.motionCurve,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: context.palette.ask.withValues(alpha: open ? .6 : 0),
        shape: context.style.shapeOf(grouped
            ? BorderRadius.zero
            : BorderRadius.circular(AppShape.innerOf(context))),
      ),
      child: Column(
        children: [
          SpaceChatTile(
            space: space,
            me: _me,
            dense: dense,
            expanded: open,
            onToggle: () => _toggleSpace(space.spaceId),
          ),
          AnimatedSize(
            duration: context.motion(220),
            curve: context.motionCurve,
            alignment: Alignment.topCenter,
            child: open
                ? SpaceRooms(
                    rooms: space.orderedRooms,
                    me: _me,
                    dense: dense,
                    onOpen: _open,
                    onMenu: (chat, at, anchor) =>
                        _chatMenu(chat, at: at, anchor: anchor),
                    agentOf: _chats.agentOf,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
