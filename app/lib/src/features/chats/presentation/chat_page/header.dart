part of '../chat_page.dart';

const _tabsBarHeight = 62.0;

/// Header.
mixin _ChatPageHeader on _ChatPageBase {
  /// Opens the profile of who the chat is with. Buddy and Saved have none.
  VoidCallback? get _openPeer {
    final peer = chat.peer;
    if (!chat.direct || chat.saved || chat.isBuddy || peer == null) return null;
    if (peer.isAgent) {
      if (peer.botId.isEmpty) return null;
      return () => unawaited(entry.showExploreEntity(context, widget.dependencies, section: 'Agents', title: peer.displayName, id: peer.botId));
    }
    return () => unawaited(entry.showAccountProfile(context, widget.dependencies, accountId: peer.id, handle: peer.handle));
  }

  /// The arrow (or the cross of a floating panel) at the bar's start.
  Widget? _back(BuildContext context) {
    final back = widget.onBack;
    final modal = widget.asModal;
    if (back == null &&
        (widget.embedded || !(modal || Navigator.of(context).canPop()))) {
      return null;
    }
    return IconButton(
      tooltip: modal ? context.l10n.close : context.l10n.back,
      onPressed: back ?? () => Navigator.of(context).maybePop(),
      icon: Icon(modal ? AppIcons.close : AppIcons.chevronBack),
    );
  }

  Widget _menu() => AppPopupMenuButton<String>(
        tooltip: context.l10n.chatOptions,
        icon: const Icon(AppIcons.more),
        onSelected: (value) {
          switch (value) {
            case 'voice':
              unawaited(_openVoiceSheet());
            case 'pin':
              unawaited(_togglePin());
            case 'clear':
              unawaited(_clear());
            case 'block':
              unawaited(_toggleBlock());
            case 'report':
              unawaited(reportToAdmins(context, _service,
                  spaceId: chat.spaceId,
                  roomId: chat.roomId,
                  peer: chat.direct ? _peerId : ''));
          }
        },
        itemBuilder: (context) => [
          if (_isAiChat)
            PopupMenuItem(
              value: 'voice',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.audioLines),
                title: Text(context.l10n.voiceCall),
              ),
            ),
          // The assistant (an AI chat) cannot be pinned; one pinned before keeps the row so it can be unpinned.
          if (!_isAiChat || chat.pinned)
          PopupMenuItem(
              value: 'pin',
              child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(chat.pinned
                      ? AppIcons.pinFilled
                      : AppIcons.pin),
                  title: Text(chat.pinned ? context.l10n.unpinChat : context.l10n.pinChat))),
          if (chat.direct)
            PopupMenuItem(
                value: 'clear',
                child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.trash2),
                    title: Text(context.l10n.deleteChatForMe))),
          if (chat.direct && !chat.saved)
            PopupMenuItem(
                value: 'block',
                child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.blocked),
                    title: Text(chat.blocked ? context.l10n.unblock : context.l10n.block2))),
          if (!chat.saved)
            PopupMenuItem(
                value: 'report',
                child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.flag),
                    title: Text(context.l10n.reportChat))),
        ],
      );

  bool get _canCall =>
      chat.direct &&
      !chat.saved &&
      !chat.blocked &&
      !(chat.peer?.isAgent ?? false) &&
      (chat.peer?.id.isNotEmpty ?? false);

  /// Work and routines stay on the direct-chat bar. The room list header
  /// that usually holds them is hidden under the collapsing avatar.
  List<Widget> _directHeaderActions() => [
        // Each entry is there only while the room has something in it; an agent asked in the chat fills them.
        if (_roomChrome.showWork)
          IconButton(
            tooltip: context.l10n.work,
            visualDensity: VisualDensity.compact,
            onPressed: () => _roomChrome.openWork?.call(),
            icon: const Icon(AppIcons.history),
          ),
        if (_roomChrome.showRoutines)
          IconButton(
            tooltip: context.l10n.routines,
            visualDensity: VisualDensity.compact,
            onPressed: () => _roomChrome.openRoutines?.call(),
            icon: const Icon(AppIcons.clock),
          ),
        if (_hasDesk)
          IconButton(
            tooltip: context.l10n.hideDesk,
            visualDensity: VisualDensity.compact,
            onPressed: _hideDesk,
            icon: const Icon(AppIcons.eyeOff),
          ),
        ..._callActions(),
      ];

  List<Widget> _callActions() {
    if (!_canCall) return const [];
    final peer = chat.peer!;
    return [
      IconButton(
        tooltip: context.l10n.voiceCall,
        visualDensity: VisualDensity.compact,
        icon: Icon(AppIcons.phone, size: context.iconSize(20)),
        onPressed: () async {
          await _callPage.ensure();
          if (!mounted) return;
          await call_page.startDirectCall(
            context,
            widget.dependencies,
            peerId: peer.id,
            peerLabel: chat.title,
          );
        },
      ),
      IconButton(
        tooltip: context.l10n.videoCall,
        visualDensity: VisualDensity.compact,
        icon: Icon(AppIcons.video, size: context.iconSize(20)),
        onPressed: () async {
          await _callPage.ensure();
          if (!mounted) return;
          await call_page.startDirectCall(
            context,
            widget.dependencies,
            peerId: peer.id,
            peerLabel: chat.title,
            video: true,
          );
        },
      ),
    ];
  }

  /// Talks with this chat's Buddy or agent aloud: listening starts as the
  /// sheet opens, and closing it ends the call.
  Future<void> _openVoiceSheet() async {
    final voice = _voice;
    if (voice == null) return;
    unawaited(voice.start());
    await showFloatingPanel(
      context,
      AgentVoiceSheet(
        title: chat.title,
        voice: voice,
        isBuddy: chat.isBuddy,
        peerAvatar: chat.peer?.avatar ?? '',
      ),
      maxWidth: 420,
      maxHeight: 640,
      barrierLabel: context.l10n.closeVoiceCall,
    );
    await voice.end();
  }

  double get _avatarHeaderHeight => chat.direct ? FloatingChatPill.height : 0;

  /// Collapsing avatar + Desk/Chat tabs; rides up as the avatar collapses.
  double get _chromeHeight {
    if (!chat.direct) return 0;
    return _avatarHeaderHeight + (_showDualTabs ? _tabsBarHeight : 0);
  }

  String get _headerSubtitle {
    if (chat.isBuddy) {
      return inlineText(context, 'Ready to help', 'آماده‌ی کمک');
    }
    final peer = chat.peer;
    if (peer?.isAgent ?? false) return context.l10n.aiAgent;
    if (peer == null) return context.l10n.directChat;
    final handle = peer.handle.isNotEmpty ? '@${peer.handle}' : '';
    if (handle.isEmpty) return context.l10n.directChat;
    return context.l10n.directChat2(handle);
  }

  /// Avatar in the collapsing DM header: Decillion's own creature for the
  /// personal assistant, the agent's creature (or picture) for other AI, the
  /// other person's picture for person↔person.
  Widget _headerAvatar(double size) {
    if (chat.isBuddy) {
      return DecillionPet(
        size: size,
        mood: _voice?.state == LiveState.listening
            ? PetMood.asking
            : _page.working.isNotEmpty
                ? PetMood.working
                : PetMood.idle,
        interactive: true,
      );
    }
    if (_isAiChat) {
      final peer = chat.peer;
      return BotAvatar(
        bot: Bot(
          id: peer?.botId.isNotEmpty == true ? peer!.botId : (peer?.id ?? ''),
          ownerId: '',
          accountId: peer?.id ?? '',
          name: chat.title,
          kind: 'agent',
          vmType: '',
          status: '',
          avatar: peer?.avatar ?? '',
        ),
        radius: size / 2,
        ring: false,
        mood: _voice?.state == LiveState.listening
            ? PetMood.asking
            : _page.working.isNotEmpty
                ? PetMood.working
                : PetMood.idle,
      );
    }
    return ChatAvatar(chat: chat, radius: size / 2);
  }
}
