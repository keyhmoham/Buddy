part of '../room_chat.dart';

/// Message actions.
mixin _RoomChatMessageActions on _RoomChatBase {
  @override
  RoomMessage? _byId(String id) {
    for (final m in widget.messages) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Future<void> _messageMenu(RoomMessage m, {Offset? at, BuildContext? anchor}) async {
    if (m.id.isEmpty || m.kind == 'log') return;
    final mine = _isMine(m);
    final canWrite = widget.onSend != null && widget.composerNotice == null;
    final actionsApi = _actions;
    final canSocial = actionsApi != null && m.id.isNotEmpty;
    final actions = <(IconData, String, String)>[
      if (canWrite && (actionsApi?.canReplyTo(m) ?? true)) (AppIcons.reply, appL10n.data('Reply'), 'reply'),
      if (canSocial && actionsApi.canReact) (AppIcons.smilePlus, appL10n.data('React'), 'react'),
      if ((actionsApi?.canForwardMessage(m) ?? true) && (m.body.trim().isNotEmpty || m.attachments.isNotEmpty))
        (AppIcons.forwardTo, appL10n.data('Forward'), 'forward'),
      if (m.body.trim().isNotEmpty) (AppIcons.copy, appL10n.data('Copy text'), 'copy'),
      if (mine && widget.onEdit != null && canWrite && (actionsApi?.canEdit(m) ?? true) && m.body.trim().isNotEmpty)
        (AppIcons.pencil, appL10n.data('Edit'), 'edit'),
      if (m.edited && (actionsApi?.canViewEditHistory ?? true))
        (AppIcons.history, appL10n.data('Edit history'), 'history'),
      if (canSocial && actionsApi.canKeep && !mine && m.attachments.isNotEmpty)
        (AppIcons.bookmarkPlus, appL10n.data('Keep files'), 'keep'),
      if (canSocial && actionsApi.canHide) (AppIcons.eyeOff, appL10n.data('Hide for me'), 'hide'),
      if (widget.onDelete != null &&
          (actionsApi?.canDelete(m, mine: mine, moderator: widget.canModerate) ?? (mine || widget.canModerate)))
        (AppIcons.trash2, appL10n.data('Delete for everyone'), 'delete'),
      if (!mine && widget.onReport != null) (AppIcons.flag, appL10n.data('Report'), 'report'),
      if (actionsApi != null)
        for (final e in actionsApi.extraMessageActions(m)) (e.$1, e.$2, 'x:${e.$3}'),
    ];
    if (actions.isEmpty) return;
    final picked = await showActions<String>(
      context,
      [
        for (final (icon, label, value) in actions)
          (value: value, icon: icon, label: label, danger: value == 'delete' || value == 'report'),
      ],
      anchor: anchor,
      at: at,
    );
    if (!mounted || picked == null) return;
    if (picked.startsWith('x:')) {
      await _actions?.runMessageAction(context, m, picked.substring(2));
      return;
    }
    switch (picked) {
      case 'reply':
        setState(() {
          _editing = null;
          _replyTo = m;
        });
      case 'react':
        await _pickReaction(m, anchor: anchor, at: at);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body));
        if (mounted) {
          context.showMessage(context.l10n.copied);
        }
      case 'edit':
        setState(() {
          _replyTo = null;
          _editing = m;
          input.text = m.body;
        });
      case 'forward':
        await showForwardMessageSheet(
          context,
          message: m,
          fromName: _isMine(m) ? 'you' : _senderOf(m).name,
          excludeSpaceId: widget.spaceId,
          excludeRoomId: widget.roomId,
        );
      case 'history':
        final api = _actions;
        if (api is ServiceChatActions) {
          await showMessageEditHistory(context, message: m);
        } else if (api != null) {
          await api.showEditHistory(context, m);
        }
      case 'keep':
        await _keepFiles(m);
      case 'hide':
        await _hideForMe(m);
      case 'delete':
        final ok = await askFirst(
          context,
          title: context.l10n.deleteThisMessage,
          text: context.l10n.itIsRemovedForEveryoneIn,
          action: context.l10n.delete2,
          danger: true,
        );
        if (ok) await widget.onDelete?.call(m);
      case 'report':
        await widget.onReport?.call(m);
    }
  }

  Future<void> _pickReaction(RoomMessage m, {BuildContext? anchor, Offset? at}) async {
    final choices = _actions?.reactionChoices() ?? Future.value(const ReactionChoices());
    final mine = {
      for (final r in m.reactions)
        if (r.userId == widget.me) r.emoji,
    };
    final emoji = await showAppPicker<String>(
      context: context,
      isScrollControlled: true,
      // On a wide window it opens at the message, like its menu.
      anchor: anchor != null && anchor.mounted ? anchor : null,
      anchorPoint: at,
      builder: (context) => SafeArea(
        child: Padding(
          // Above the keyboard while searching.
          padding: EdgeInsets.fromLTRB(
            context.space(12),
            context.space(12),
            context.space(12),
            context.space(20) + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ReactionPicker(choices: choices, mine: mine, onPick: (e) => Navigator.pop(context, e)),
        ),
      ),
    );
    if (!mounted || emoji == null) return;
    await _react(m, emoji);
  }

  Future<void> _react(RoomMessage m, String emoji) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.react(m, emoji);
      if (mounted) {
        setState(() => _myReaction[m.id] = emoji);
        context.showMessage(context.l10n.reacted(emoji));
      }
    } catch (e) {
      if (mounted) {
        context.showMessage(context.l10n.couldNotReact(errorText(e)));
      }
    }
  }

  Future<void> _hideForMe(RoomMessage m) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.hide(m);
      if (mounted) {
        setState(() => _hiddenHere.add(m.id));
        context.showMessage(context.l10n.hiddenForYou);
      }
    } catch (e) {
      if (mounted) {
        context.showMessage(context.l10n.couldNotHide(errorText(e)));
      }
    }
  }

  List<RoomMessage> get _visibleMessages =>
      widget.messages.where((m) => !_hiddenHere.contains(m.id)).toList(growable: false);

  Future<void> _keepFiles(RoomMessage m) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.keep(m);
      if (mounted) {
        context.showMessage(context.l10n.keptInYourStorage);
      }
    } catch (e) {
      if (mounted) {
        context.showMessage(context.l10n.couldNotKeepFiles(errorText(e)));
      }
    }
  }

  @override
  Widget _reactionChips(RoomMessage m, Color fg) {
    final counts = <String, int>{};
    for (final r in m.reactions) {
      counts[r.emoji] = (counts[r.emoji] ?? 0) + 1;
    }
    final mine = (_actions?.optimisticReactions ?? true) ? _myReaction[m.id] : null;
    if (mine != null && mine.isNotEmpty) {
      counts[mine] = (counts[mine] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 4)),
      child: Wrap(
        spacing: context.space(4),
        runSpacing: context.space(4),
        children: [
          for (final e in counts.entries)
            Container(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 9, vertical: 3)),
              decoration: ShapeDecoration(
                color: TelegramChat.of(context).fill(_isMine(m)).withValues(alpha: .18),
                shape: const StadiumBorder(),
              ),
              child: Text(
                e.value > 1 ? '${e.key} ${e.value}' : e.key,
                style: TextStyle(fontSize: context.text.label, height: 1.55),
              ),
            ),
        ],
      ),
    );
  }
}
