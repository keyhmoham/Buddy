part of '../workspace_screen.dart';

/// Height of the room's phone bar: the same as every messenger chat bar.
const _phoneBarHeight = FloatingChatPill.height;

/// Header.
mixin _WorkspaceScreenHeader on _WorkspaceScreenBase {
  /// The room's own menu: its threads, the agents' work and its routines.
  /// They read the room chat's handlers when tapped, since it fills them in
  /// as it builds.
  List<MenuAction> _roomMenu(BuildContext context) => [
    MenuAction(
      icon: const Icon(AppIcons.messagesSquare),
      label: _chrome.threadsLabel.isEmpty
          ? context.l10n.threads
          : _chrome.threadsLabel,
      onTap: () => _chrome.openThreads?.call(),
    ),
    // Work and Routines are there only while the room has some; an agent asked in the chat fills them.
    if (_chrome.showWork)
      MenuAction(
        icon: const Icon(AppIcons.history),
        label: context.l10n.work,
        onTap: () => _chrome.openWork?.call(),
      ),
    if (_chrome.showRoutines)
      MenuAction(
        icon: const Icon(AppIcons.clock),
        label: context.l10n.routines,
        onTap: () => _chrome.openRoutines?.call(),
      ),
    if (_hasDesk)
      MenuAction(
        icon: const Icon(AppIcons.eyeOff),
        label: context.l10n.hideDesk,
        onTap: () {
          FeatureVisibility.hide(
            FeatureVisibility.desk,
            _deskKey,
            deskController.state.version,
          );
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(context.l10n.hiddenUntilSomethingNew)),
          );
        },
      ),
  ];

  /// How many are in the space; 0 until it is known.
  int _memberCount(String spaceId) {
    if (spaceId.isEmpty) return 0;
    if (!_members.containsKey(spaceId)) {
      _members[spaceId] = 0;
      unawaited(() async {
        try {
          final p = await widget.dependencies.service.fetchSpaceProfile(spaceId);
          if (mounted && p.memberCount > 0) {
            setState(() => _members[spaceId] = p.memberCount);
          }
        } catch (_) {
          // The room's name stands alone.
        }
      }());
    }
    return _members[spaceId]!;
  }

  Widget _roomPhoneHeader(BuildContext context, bool compact) {
    final space = session.spaceFor(workspace);
    final thread = session.roomThreads[session.currentRoomId]?.title ?? '';
    final roomName = room ?? '';
    final name = space?.name ?? workspace;
    final subtitle = thread.isEmpty
        ? (roomName == name ? '' : roomName)
        : (roomName.isEmpty || roomName == name
              ? thread
              : '$roomName · $thread');
    final image = widget.dependencies.service.avatarImage(space?.avatar ?? '');
    final members = _memberCount(space?.id ?? '');
    return FloatingChatHeader(
      onRoom: () => scaffoldKey.currentState?.openDrawer(),
      roomTooltip: context.l10n.roomsAndWorkspace,
      title: name,
      subtitle: [
        if (subtitle.isNotEmpty) subtitle,
        if (members > 0)
          inlineText(
            context,
            '$members ${members == 1 ? 'member' : 'members'}',
            '${localDigits(context, '$members')} عضو',
          ),
      ].join(' · '),
      leading: IconButton(
        tooltip: context.l10n.back,
        visualDensity: VisualDensity.compact,
        onPressed: widget.onBackToFeed == null ? goHome : _leaveToFeed,
        icon: const Icon(AppIcons.chevronBack),
      ),
      avatarBuilder: (size) => AvatarFace(
        size: size,
        borderRadius: context.avatarBorderRadius(size),
        backgroundColor: Colors.transparent,
        foregroundImage: image,
        onImageError: image == null ? null : (_, __) {},
        child: LetterTile(name.isEmpty ? 'S' : name, size: size),
      ),
      actions: [
        if (room != null)
        for (final a in _roomMenu(context))
          IconButton(tooltip: a.label, icon: a.icon, onPressed: a.onTap),
      ],
    );
  }

  Widget _workspaceHeader(
    BuildContext context,
    bool compact, {
    bool anchored = false,
  }) {
    if ((room != null || context.flatDesign) &&
        !anchored &&
        (compact || MediaQuery.sizeOf(context).width < 720)) {
      return ListenableBuilder(
        listenable: widget.dependencies.sessionController,
        builder: (context, _) => _roomPhoneHeader(context, compact),
      );
    }
    return ThemeSlotHost(
      slot: ThemeChromeSlots.floatingAppBar,
      child: ThemeSlotHost(
        slot: FeatureSlots.workspaceHeader,
        child: ListenableBuilder(
          listenable: widget.dependencies.sessionController,
          builder: (context, _) => WorkspaceHeader(
            room: room,
            compact: compact,
            anchored: anchored,
            handle: widget.dependencies.sessionController.session?.handle ?? '',
            accountId:
                widget.dependencies.sessionController.session?.accountId ?? '',
            avatar: widget.dependencies.service.avatarImage(
              widget.dependencies.sessionController.avatar,
            ),
            onBackToFeed: widget.onBackToFeed == null ? null : _leaveToFeed,
            onGoHome: goHome,
            menuActions: room == null ? const [] : _roomMenu(context),
            onOpenLibrary: compact
                ? () => scaffoldKey.currentState?.openDrawer()
                : () => setState(() => _libraryOpen = !_libraryOpen),
            onOpenSpaceFeed: !compact && MediaQuery.sizeOf(context).width < 720
                ? _openSpaceFeed
                : null,
            onOpenProfile: compact
                ? null
                : (anchor) => AppRoutes.current.openProfileMenu(
                    context,
                    widget.dependencies,
                    anchor: anchor,
                  ),
          ),
        ),
      ),
    );
  }

  @override
  void _search(BuildContext context) => _sheet(
    context,
    SearchPanel(
      workspace: workspace,
      spaceId: session.spaceFor(workspace)?.id ?? '',
      dependencies: widget.dependencies,
    ),
    maxWidth: 920,
  );

  void _sheet(BuildContext context, Widget child, {double maxWidth = 1180}) =>
      showFloatingPanel(context, child, maxWidth: maxWidth);

  @override
  void _openSpaceSettings() {
    final sp = session.spaceFor(workspace);
    if (sp == null) return;
    _sheet(
      context,
      SpaceSettingsPanel(
        dependencies: widget.dependencies,
        space: sp,
        onUpdated: (updated) {
          session.loadWorkspaces();
          if (updated.id != session.activeSpaceId && mounted) {
            switchWorkspace(updated.name, spaceId: updated.id);
          }
        },
        onExit: () {
          Navigator.of(context).pop();
          session.loadWorkspaces();
        },
      ),
      maxWidth: 880,
    );
  }
}
