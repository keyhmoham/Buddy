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
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 6, 3),
      decoration: BoxDecoration(
        color: line.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(4),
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
                fontSize: TelegramChat.nameSize,
                fontWeight: FontWeight.w600,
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
                fontSize: TelegramChat.nameSize,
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
    final flat = context.flatDesign;
    final boxed = !sender.agent || (flat && !widget.plainAgents);
    final tg = TelegramChat.of(context);
    // Telegram's own ink on its own bubbles; what an agent writes sits on the page, so it keeps the theme's.
    final fg = boxed ? tg.text(mine) : scheme.onSurface;
    final faint = boxed ? tg.time(mine) : fg.withValues(alpha: .6);
    final bool direct = widget.receipts || (flat && widget.twoPeople);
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
    final stampInBody = !flat && custom != null && framing == BodyFraming.plain;
    // A short plain line carries its time on the same line (as Telegram does), not on a line of its own.
    // The app's own design gives the time a line of its own under every message.
    final inlineStamp = !flat &&
        boxed &&
        !withPhoto &&
        m.attachments.isEmpty &&
        m.replyTo.isEmpty &&
        widget.bodyBuilder == null &&
        hasText &&
        !RegExp(r'[`*_#>\[|]').hasMatch(m.body) &&
        (deps == null || proxyPathIn(m.body) == null) &&
        m.reactions.isEmpty;
    // What the assistant writes is a page to read: no time under it.
    final lineStamp = (flat && boxed) || (!flat && !photoOnly && !inlineStamp && !stampInBody);
    final stampReserve = (m.edited ? 64.0 : 34.0) + (mine && widget.receipts ? 20 : 0);
    // The time sits at the end of the text it belongs to: an English message in the Persian app ends on the right, a
    // Persian one in the English app on the left, whatever the app's own direction is.
    final bodyDir = flat
        ? Directionality.of(context)
        : scriptDirectionOf(m.body) ?? Directionality.of(context);
    final width = MediaQuery.sizeOf(context).width;
    // What an agent writes is long: it takes the line's whole width.
    final bubbleMax = sender.agent
        ? 540.0
        : TelegramChat.maxBubble(width, flat: flat);
    final photoWidth = bubbleMax.clamp(200.0, 300.0) - (flat ? 8 : 0);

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
          : Text(time, textDirection: TextDirection.ltr, style: TextStyle(fontSize: TelegramChat.timeSize, height: flat ? 1.55 : 1.1, color: ink));
      final row = Directionality(
        textDirection: onPhoto ? Directionality.of(context) : bodyDir,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          // In a direct chat, the caller's messages show whether the other side has read them.
          if (mine && widget.receipts) ...[
            const SizedBox(width: 3),
            Icon(
              seen ? AppIcons.checkCheck : AppIcons.check,
              size: 15,
              semanticLabel: seen ? context.l10n.seen : context.l10n.sent,
              color: onPhoto ? Colors.white : (boxed ? tg.checkOut : faint),
            ),
          ],
        ],
      ));
      if (!onPhoto) return row;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .42),
          borderRadius: BorderRadius.circular(10),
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
          radius: flat && withPhoto
              ? 14
              : photoOnly
              ? TelegramChat.mediaRadius
              : 0,
          maxWidth: boxed && (f.isImage || f.isVideo) ? photoWidth : 240,
          overlay: overlay,
        );

    // The text of a bubble keeps its own side padding when a photo takes the frame's edge.
    Widget pad(Widget w) => withPhoto
        ? Padding(
            padding: flat
                ? const EdgeInsets.symmetric(horizontal: 8, vertical: 1)
                : const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            child: w,
          )
        : w;

    // A photo alone is just the picture, softly rounded; a photo with words fills the top of the bubble edge to edge.
    final bubble = Container(
      clipBehavior: withPhoto && !photoOnly ? Clip.antiAlias : Clip.none,
      padding: !boxed
          ? (flat
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
                : const EdgeInsets.symmetric(vertical: 2))
          : flat
          ? (withPhoto
                ? const EdgeInsets.all(4)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8))
          : withPhoto
          ? (photoOnly ? EdgeInsets.zero : const EdgeInsets.only(bottom: 4))
          : TelegramChat.padding,
      decoration: boxed && (flat || !photoOnly)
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
          fontSize: TelegramChat.textSize,
          height: !flat ? 1.25 : (boxed ? 1.55 : 1.75),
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
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          sender.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: TelegramChat.nameSize,
                            fontWeight: FontWeight.w600,
                            color: tg.sender(context, m.senderId),
                          ),
                        ),
                      ),
                      if (sender.agent) ...[
                        const SizedBox(width: 4),
                        const AiTag(),
                      ],
                    ],
                  ),
                ),
              ),
            if (m.replyTo.isNotEmpty) pad(_quote(m, fg)),
            if (custom != null)
              withPhoto
                  ? (photoOnly
                        ? (flat
                              ? custom
                              : Stack(children: [custom, PositionedDirectional(end: 7, bottom: 6, child: stamp(onPhoto: true))]))
                        : custom)
                  : stampInBody
                  ? BubbleStamp(
                      reserve: (m.edited ? 64 : 34) + (mine && widget.receipts ? 20 : 0),
                      stamp: stamp(onPhoto: false),
                      child: pad(custom),
                    )
                  : pad(custom)
            else ...[
              for (var i = 0; i < m.attachments.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: photoOnly ? (i == m.attachments.length - 1 ? 0 : (flat ? 4 : 3)) : 4),
                  child: attachment(
                    m,
                    m.attachments[i],
                    overlay: !flat && photoOnly && i == m.attachments.length - 1
                        ? stamp(onPhoto: true)
                        : null,
                  ),
                ),
              if (hasText && inlineStamp)
                // The time rides at the end of the last line (or under it when the line is full): the bubble is only as wide as its text.
                Directionality(
                  textDirection: bodyDir,
                  child: Stack(
                  children: [
                    Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: m.body.trim()),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.bottom,
                              child: SizedBox(width: (m.edited ? 64 : 34) + (mine && widget.receipts ? 20 : 0), height: 14),
                            ),
                          ],
                        ),
                      ),
                    PositionedDirectional(end: 0, bottom: 1, child: stamp(onPhoto: false)),
                  ],
                ))
              else if (hasText)
                for (final w in _agUiBody(context, m, deps, fg))
                  pad(AutoDirection(text: m.body, child: w)),
            ],
            // A gateway proxy message gets an "open in webview" button
            // so the room's users can view the page served from the
            // sandbox behind it.
            if (deps != null && proxyPathIn(m.body) != null)
              pad(
                Padding(
                  padding: const EdgeInsets.only(top: 6),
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
            if (lineStamp)
              flat
                  ? SizedBox(height: 20, width: stampReserve + (withPhoto ? 16 : 0))
                  : pad(SizedBox(height: 16, width: stampReserve)),
          ],
        ),
            if (lineStamp)
              Positioned(
                left: bodyDir == TextDirection.rtl ? (withPhoto ? (flat ? 8 : 11) : 0) : null,
                right: bodyDir == TextDirection.ltr ? (withPhoto ? (flat ? 8 : 11) : 0) : null,
                bottom: flat ? 0 : (withPhoto ? 5 : 1),
                child: stamp(onPhoto: false),
              ),
          ],
        ),
      ),
    );
    // Beside someone else's bubble in a group: their picture, at the foot of their run.
    final showAvatar = boxed && !mine && !direct;
    Widget? avatar;
    if (sender.agent && widget.plainAgents && flat) {
      avatar = null;
    } else if (sender.agent) {
      avatar = SizedBox(
        width: flat ? 32 : 36,
        child: (flat ? joinedBelow : continued)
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
                radius: flat ? 16 : 15,
              )),
      );
    } else if (showAvatar) {
      avatar = SizedBox(
        width: 32,
        child: joinedBelow
            ? null
            : Builder(
                builder: (context) {
                  final faceSize = flat ? 32.0 : 30.0;
                  final corners = flat
                      ? BorderRadius.circular(11)
                      : context.avatarBorderRadius(faceSize);
                  final picture =
                      _actions?.avatarOf(m) ?? Avatars.of(_avatarOf(m));
                  final face = AvatarFace(
                    size: faceSize,
                    borderRadius: corners,
                    foregroundImage: picture,
                    onImageError: picture == null ? null : (_, __) {},
                    backgroundColor: flat
                        ? Colors.transparent
                        : ThemeRoles.wellFill(context),
                    child: flat
                        ? LetterTile(sender.name, size: faceSize)
                        : Icon(
                            AppIcons.person,
                            size: 17,
                            color: ThemeRoles.wellInk(context),
                          ),
                  );
                  return _tappableFace(m, face);
                },
              ),
      );
    }
    final row = Padding(
      padding: EdgeInsets.only(
        top: flat ? ChatMetrics.messageGap : (continued ? 2 : 8),
      ),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: sender.agent && !flat
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          if (mine) const SizedBox(width: 32),
          if (!mine && avatar != null) ...[
            avatar,
            SizedBox(width: flat ? 8 : 6),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: bubbleMax),
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (sender.agent && !boxed && !flat && !continued)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              sender.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppText.small,
                                fontWeight: FontWeight.w700,
                                color: scheme.tertiary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          MiniTag('AI', scheme.tertiary),
                        ],
                      ),
                    ),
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
          if (!flat) SizedBox(width: mine ? 8 : 12),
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
            padding: EdgeInsets.only(
              bottom: parsed.caption.trim().isNotEmpty ? 8 : 0,
            ),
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
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: AgUiSkeleton(),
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
            padding: const EdgeInsets.only(top: 8),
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
        Text(plain, style: TextStyle(color: fg, fontSize: AppText.body, height: 1.4)),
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
