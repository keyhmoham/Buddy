part of '../room_chat.dart';

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String _dayLabel(BuildContext context, DateTime t) {
  final now = DateTime.now();
  if (_sameDay(t, now)) return context.l10n.today;
  if (_sameDay(t, now.subtract(const Duration(days: 1)))) return context.l10n.yesterday;
  final locale = Localizations.localeOf(context).toString();
  try {
    return (t.year == now.year ? DateFormat.MMMMd(locale) : DateFormat.yMMMMd(locale)).format(t);
  } catch (_) {
    return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }
}

String _msgTime(DateTime t) =>
    '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

/// One message as it is drawn.
mixin _RoomChatBubble on _RoomChatBase {
  // The answered message, quoted at the top of a reply.
  Widget _quote(RoomMessage m, Color fg) {
    final original = _byId(m.replyTo);
    final tg = TelegramChat.of(context);
    final mine = _isMine(m);
    final line = tg.line(mine);
    return Container(
      margin: context.insets(const EdgeInsets.only(bottom: 4)),
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(8, 2, 6, 3)),
      decoration: BoxDecoration(
        color: line.withValues(alpha: .1),
        borderRadius: context.corners(4),
        border: BorderDirectional(start: BorderSide(color: line, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (original != null)
            Text(
              _isMine(original) ? context.l10n.you : _senderOf(original).name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.text.label,
                fontWeight: context.weight(600),
                color: tg.name(mine),
              ),
            ),
          AutoDirection(
            text: original == null ? '' : _quoteText(original),
            child: Text(
              original == null ? context.l10n.anEarlierMessage : _quoteText(original),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.text.label,
                fontStyle: original == null ? FontStyle.italic : FontStyle.normal,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget _chatBubble(
    BuildContext context,
    RoomMessage m, {
    RoomMessage? previous,
    RoomMessage? next,
  }) {
    // Microtool replies (kind tool) are for the desk / command path —
    // never list them in chat (they are not conversation).
    if (m.kind == 'tool') {
      return const SizedBox.shrink();
    }
    // Agentic-flow content (buddy's plans, dispatches, tool/sandbox outputs)
    // renders as a collapsible log section rather than a chat bubble.
    if (m.kind == 'log') {
      return LogSection(
        title: logTitle(m.body),
        body: m.body,
        expanded: _expandedLogs.contains(m.id),
        onToggle: () => _toggleLog(m.id),
        dependencies: widget.dependencies,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final mine = _isMine(m);
    // Consecutive messages from the same sender are grouped: they sit close
    // together, and only the first shows the sender.
    bool sameRun(RoomMessage? o) =>
        o != null &&
        o.kind != 'log' &&
        o.kind != 'tool' &&
        o.senderId == m.senderId &&
        o.senderIsAgent == m.senderIsAgent &&
        o.createdAt.difference(m.createdAt).inMinutes.abs() < 5;
    final continued = sameRun(previous);
    final joinedBelow = sameRun(next);
    final time = localDigits(context, _msgTime(m.createdAt));
    final deps = widget.dependencies;
    final sender = _senderOf(m);
    final seen =
        mine &&
        widget.receipts &&
        widget.peerSeenAt != null &&
        !m.createdAt.isAfter(widget.peerSeenAt!);
    // Every person's message sits in a bubble (yours tinted, theirs neutral);
    // what an agent writes is long-form and stays plain text on the page, under
    // its name. A direct chat has no avatars or names: it is two people.
    final boxed = !sender.agent || !widget.plainAgents;
    final tg = TelegramChat.of(context);
    // Telegram's own ink on its own bubbles; what an agent writes sits on the page, so it keeps the theme's.
    final fg = boxed ? tg.text(mine) : scheme.onSurface;
    final faint = boxed ? tg.time(mine) : fg.withValues(alpha: .6);
    final bool direct = widget.receipts || widget.twoPeople;
    final images = m.attachments.where((f) => f.isImage && !f.isFolder).toList();
    final hasText = m.body.trim().isNotEmpty;
    // A photo (or photos) alone is the whole bubble: a thin frame, the time on the picture.
    final framing = boxed ? (widget.bodyFraming?.call(m) ?? BodyFraming.none) : BodyFraming.none;
    final custom = widget.bodyBuilder?.call(context, m, fg);
    final photoOnly = boxed && custom != null && framing == BodyFraming.mediaOnly && m.replyTo.isEmpty && !m.edited ||
        boxed &&
        images.isNotEmpty &&
        images.length == m.attachments.length &&
        !hasText &&
        m.replyTo.isEmpty &&
        widget.bodyBuilder == null &&
        !m.edited;
    final media = m.attachments.where((f) => (f.isImage || f.isVideo) && !f.isFolder).toList();
    final withPhoto = boxed && (media.isNotEmpty || (custom != null && (framing == BodyFraming.mediaOnly || framing == BodyFraming.mediaTop)));
    // The app's own design gives the time a line of its own under every message.
    // What the assistant writes is a page to read: no time under it.
    final stampReserve = (m.edited ? 64.0 : 34.0) + (mine && widget.receipts ? 20 : 0);
    // The time sits at the end of the text it belongs to: an English message in the Persian app ends on the right, a
    // Persian one in the English app on the left, whatever the app's own direction is.
    final bodyDir = Directionality.of(context);
    final width = MediaQuery.sizeOf(context).width;
    // What an agent writes is long: it takes the line's whole width.
    final bubbleMax = sender.agent
        ? 540.0
        : TelegramChat.maxBubble(context, width);
    final photoWidth = bubbleMax.clamp(200.0, 300.0) - 8;

    Widget stamp({required bool onPhoto}) {
      final ink = onPhoto ? Colors.white : faint;
      final label = m.edited
          ? EditedLabel(
              time: time,
              color: ink,
              onTap: deps == null || !(_actions?.canViewEditHistory ?? true)
                  ? null
                  : () {
                      final api = _actions;
                      if (api is ServiceChatActions) {
                        showMessageEditHistory(context, service: deps.service, message: m);
                      } else {
                        api?.showEditHistory(context, m);
                      }
                    },
            )
          : Text(time, textDirection: TextDirection.ltr, style: TextStyle(fontSize: context.text.small, height: 1.55, color: ink));
      final row = Directionality(
        textDirection: onPhoto ? Directionality.of(context) : bodyDir,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          // In a direct chat, the caller's messages show whether the other side has read them.
          if (mine && widget.receipts) ...[
            SizedBox(width: context.space(3)),
            Icon(
              seen ? AppIcons.checkCheck : AppIcons.check,
              size: context.iconSize(15),
              semanticLabel: seen ? context.l10n.seen : context.l10n.sent,
              color: onPhoto ? Colors.white : (boxed ? tg.checkOut : faint),
            ),
          ],
        ],
      ));
      if (!onPhoto) return row;
      return Container(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .42),
          borderRadius: context.corners(10),
        ),
        child: row,
      );
    }

    Widget attachment(RoomMessage msg, UploadedFile f, {Widget? overlay}) => AttachmentBubble(
          file: f,
          headers: _actions?.mediaHeaders ?? const {},
          resolveUrl: _actions == null
              ? null
              : (file) => _actions!.mediaUrl(file) ?? file.contentUrl,
          fetchBytes: (file) =>
              _actions?.mediaBytes(file) ?? Future.value(Uint8List(0)),
          mine: mine,
          compact: boxed && f.isImage,
          radius: withPhoto
              ? 14
              : photoOnly
              ? 14
              : 0,
          maxWidth: boxed && (f.isImage || f.isVideo) ? photoWidth : 240,
          overlay: overlay,
        );

    // The text of a bubble keeps its own side padding when a photo takes the frame's edge.
    Widget pad(Widget w) => withPhoto
        ? Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 1)),
            child: w,
          )
        : w;

    // A photo alone is just the picture, softly rounded; a photo with words fills the top of the bubble edge to edge.
    final bubble = Container(
      clipBehavior: withPhoto && !photoOnly ? Clip.antiAlias : Clip.none,
      padding: !boxed
          ? context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 4))
          : withPhoto
                ? context.insets(const EdgeInsets.all(4))
                : context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
      decoration: boxed
          ? ThemeChrome.messageBubble(
              context,
              mine: mine,
              joinedAbove: continued,
              joinedBelow: joinedBelow,
            )
          : null,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: fg,
          fontSize: context.text.body,
          height: context.style(
            boxed ? TextProps.rowLine : TextProps.longLine,
          ),
        ),
        child: Stack(
          children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (boxed && !mine && !direct && !continued)
              pad(
                Padding(
                  padding: context.insets(const EdgeInsets.only(bottom: 2)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          sender.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.label,
                            fontWeight: context.weight(600),
                            color: tg.sender(context, m.senderId),
                          ),
                        ),
                      ),
                      if (sender.agent) ...[
                        SizedBox(width: context.space(4)),
                        const AiTag(),
                      ],
                    ],
                  ),
                ),
              ),
            if (m.replyTo.isNotEmpty) pad(_quote(m, fg)),
            if (custom != null)
              withPhoto
                  ? custom
                  : pad(custom)
            else ...[
              for (var i = 0; i < m.attachments.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: photoOnly ? (i == m.attachments.length - 1 ? 0 : context.space(4)) : context.space(4)),
                  child: attachment(m, m.attachments[i]),
                ),
              if (hasText)
                for (final w in _agUiBody(context, m, deps, fg))
                  pad(AutoDirection(text: m.body, child: w)),
            ],
            // A gateway proxy message gets an "open in webview" button
            // so the room's users can view the page served from the
            // sandbox behind it.
            if (deps != null && proxyPathIn(m.body) != null)
              pad(
                Padding(
                  padding: context.insets(const EdgeInsets.only(top: 6)),
                  child: ProxyOpenButton(
                    title: proxyTitle(m.body) ?? context.l10n.sandboxService,
                    service: deps.service,
                    page: proxyPathIn(m.body) ?? '',
                  ),
                ),
              ),
            if (hasText && widget.linkPreviews)
              pad(LinkPreviewCard(service: widget.dependencies?.service, text: m.body, color: fg)),
            pad(_reactionChips(m, fg)),
            // The time sits on a line of its own under the content, drawn over this space: the bubble is as wide as its
            // content (at least wide enough for the time), never as wide as the room allows.
            if (boxed)
              SizedBox(height: 20, width: stampReserve + (withPhoto ? 16 : 0)),
          ],
        ),
            if (boxed)
              Positioned(
                left: bodyDir == TextDirection.rtl ? (withPhoto ? 8 : 0) : null,
                right: bodyDir == TextDirection.ltr ? (withPhoto ? 8 : 0) : null,
                bottom: 0,
                child: stamp(onPhoto: false),
              ),
          ],
        ),
      ),
    );
    // Beside someone else's bubble in a group: their picture, at the foot of their run.
    final showAvatar = boxed && !mine && !direct;
    Widget? avatar;
    if (sender.agent && widget.plainAgents) {
      avatar = null;
    } else if (sender.agent) {
      avatar = SizedBox(
        width: 32,
        child: joinedBelow
            ? null
            : _tappableFace(m, BotAvatar(
                bot:
                    _agentBotOf(m) ??
                    Bot(
                      id: _agentPrefsId(m),
                      ownerId: '',
                      accountId: m.senderId,
                      name: sender.name,
                      vmType: '',
                      status: '',
                      avatar: _avatarOf(m),
                    ),
                radius: 16,
              )),
      );
    } else if (showAvatar) {
      avatar = SizedBox(
        width: 32,
        child: joinedBelow
            ? null
            : Builder(
                builder: (context) {
                  final faceSize = 32.0;
                  final corners = context.avatarBorderRadius(faceSize);
                  final picture =
                      _actions?.avatarOf(m) ?? Avatars.of(_avatarOf(m));
                  final face = AvatarFace(
                    size: faceSize,
                    borderRadius: corners,
                    foregroundImage: picture,
                    onImageError: picture == null ? null : (_, __) {},
                    backgroundColor: Colors.transparent,
                    child: LetterTile(sender.name, size: faceSize),
                  );
                  return _tappableFace(m, face);
                },
              ),
      );
    }
    final row = Padding(
      padding: EdgeInsets.only(
        top: context.space(context.style(ChatProps.gap)),
      ),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (mine) SizedBox(width: context.space(32)),
          if (!mine && avatar != null) ...[
            avatar,
            SizedBox(width: context.space(8)),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: bubbleMax),
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  
                  Builder(
                    builder: (bubbleCtx) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: (d) => _messageMenu(
                        m,
                        at: d.globalPosition,
                        anchor: bubbleCtx,
                      ),
                      onSecondaryTapDown: (d) => _messageMenu(
                        m,
                        at: d.globalPosition,
                        anchor: bubbleCtx,
                      ),
                      child: bubble,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
        ],
      ),
    );
    // A new day starts with its date on a round pill, as in Telegram.
    if (previous != null && _sameDay(previous.createdAt, m.createdAt)) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [TelegramServicePill(_dayLabel(context, m.createdAt)), row],
    );
  }

  /// Caption markdown + AG-UI surface (if the body carries an `agui` fence).
  List<Widget> _agUiBody(
    BuildContext context,
    RoomMessage m,
    AppDependencies? deps,
    Color fg,
  ) {
    try {
      final offered = parseReplies(m.body);
      final parsed = parseAgUiBody(offered.text);
      final out = <Widget>[];
      final surface = parsed.surface;
      if (surface != null && surface.root != null) {
        out.add(
          Padding(
            padding: context.insets(EdgeInsets.only(
              bottom: parsed.caption.trim().isNotEmpty ? 8 : 0,
            )),
            child: _withActions(
              deps,
              AgUiSurfaceView(
                surface: surface,
                messageId: m.id,
                onReply: widget.onSend == null
                    ? null
                    : (value, {meta}) {
                        widget.onSend!(
                          value,
                          const [],
                          const [],
                          replyTo: m.id,
                        );
                      },
              ),
            ),
          ),
        );
      } else if (parsed.pending) {
        out.add(
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 4)),
            child: const AgUiSkeleton(),
          ),
        );
      }
      if (parsed.caption.trim().isNotEmpty) {
        out.add(
          RichPostContent(
            parsed.caption,
            headers: deps?.service.authHeaders() ?? const {},
            resolveUrl: deps?.service.resolveContentUrl,
            onLinkTap: deps == null
                ? null
                : (link) => openWorkspaceLink(context, deps.service, link),
          ),
        );
      }
      if (offered.replies.isNotEmpty &&
          m.id == _repliesFor &&
          widget.onSend != null) {
        out.add(
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: AgUiReplyChips(
              key: ValueKey('replies-${m.id}'),
              replies: offered.replies,
              onPick: (reply) => widget.onSend!(
                reply,
                const [],
                const [],
                replyTo: m.id,
              ),
            ),
          ),
        );
      }
      return out;
    } catch (_) {
      // Never let one bad body grey out the whole message list.
      final plain = m.body.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (plain.isEmpty) return const [];
      return [
        Text(plain, style: TextStyle(color: fg, fontSize: context.text.body, height: 1.4)),
      ];
    }
  }

  /// Gives governance cards (approvals, secrets, take-over, suggestions)
  /// the node and this conversation's project.
  Widget _withActions(AppDependencies? deps, Widget child) {
    if (deps == null) return child;
    return AgUiActions(
      invoke: (namespace, action, body) =>
          deps.service.invokeAction(namespace, action, body: body),
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      onOpenTasks: () => showTasksPanel(context, deps),
      // A login card: an app a person needs asks them to sign in, here.
      connectBuilder: (context, props) {
        final card = LoginCard.fromProps({
          ...props,
          if ('${props['space'] ?? ''}'.isEmpty) 'space': widget.spaceId,
        });
        return card == null
            ? const SizedBox.shrink()
            : McpLoginCardView(service: deps.service, card: card);
      },
      child: child,
    );
  }
}
