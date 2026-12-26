part of '../room_chat.dart';

/// Message list.
mixin _RoomChatMessageList on _RoomChatBase {
  @override
  void _toggleLog(String id) {
    setState(() {
      if (!_expandedLogs.remove(id)) _expandedLogs.add(id);
    });
  }

  Widget _olderLoading() {
    if (!widget.loadingOlder && !widget.hasMore) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 10)),
      child: Center(
        child: widget.loadingOlder
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : SizedBox(height: context.space(18)),
      ),
    );
  }

  /// The message rows with the host's own entries placed among them by time.
  List<Widget> _withExtras(List<RoomMessage> messages, List<Widget> rows) {
    if (widget.extraEntries.isEmpty) return rows;
    final extras = [...widget.extraEntries]
      ..sort((a, b) => a.at.compareTo(b.at));
    final out = <Widget>[];
    var e = 0;
    for (var i = 0; i < messages.length; i++) {
      while (e < extras.length &&
          !extras[e].at.isAfter(messages[i].createdAt)) {
        out.add(extras[e++].child);
      }
      out.add(rows[i]);
    }
    while (e < extras.length) {
      out.add(extras[e++].child);
    }
    return out;
  }

  Widget _emptyState() => widget.loadError == null
      ? const NoMessages()
      : MessagesFailed(reason: widget.loadError!, onRetry: widget.onRetryLoad);

  List<Widget> _messageChildren(
    BuildContext context,
    List<RoomMessage> messages,
    Widget? working, {
    bool withHeader = false,
  }) {
    return [
      if (withHeader) ...[_chatHeader(), SizedBox(height: context.space(10))],
      if (widget.hasMore || widget.loadingOlder) _olderLoading(),
      if (messages.isEmpty && working == null && widget.typing.isEmpty)
        (widget.loading
            ? const SkeletonMessages(
                count: 5,
                scrollable: false,
                padding: EdgeInsets.zero,
              )
            : _emptyState())
      else ...[
        ..._withExtras(
          messages,
          List.generate(
            messages.length,
            (i) {
              final bubble = _chatBubble(
                context,
                messages[i],
                previous: i == 0 ? null : messages[i - 1],
                next: i + 1 < messages.length ? messages[i + 1] : null,
              );
              return messages[i].id != _revealed
                  ? bubble
                  : KeyedSubtree(
                      key: _revealedKey,
                      child: Flash(key: ValueKey(_reveals), child: bubble),
                    );
            },
          ),
        ),
        if (working != null) working,
        if (widget.typing.isNotEmpty) _typingRow(),
      ],
    ];
  }

  Widget _messageList({
    required EdgeInsets padding,
    required List<Widget> children,
  }) => LayoutBuilder(
    builder: (context, box) {
      // A wide pane keeps the talk in one column that is easy to read.
      final spare =
          (box.maxWidth - context.style(LayoutProps.readingWidth)) / 2;
      return ChatList(
        atEnd: true,
        controller: _chatScroll,
        cacheExtent: _messageCacheExtent,
        padding: spare > padding.left
            ? padding.copyWith(left: spare, right: spare)
            : padding,
        children: children,
      );
    },
  );

  CustomPainter _wall(BuildContext context) =>
      switch (context.style(ChatProps.wall)) {
        ChatWall.glow => ChatWallPainter(context.palette),
        ChatWall.plain => ChatWallPainter(context.palette, glow: false),
        ChatWall.pattern => ChatPatternPainter(
          Theme.of(context).colorScheme.primary,
          widget.room,
        ),
      };

  Widget _typingRow() {
    final scheme = Theme.of(context).colorScheme;
    final names = widget.typing;
    final who = names.length == 1
        ? context.l10n.isTyping(names.first)
        : names.length == 2
        ? context.l10n.andAreTyping(names[0], names[1])
        : context.l10n.severalPeopleAreTyping;
    return Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(6, 8, 6, 4)),
      child: Text(
        who,
        style: TextStyle(
          fontSize: context.text.label,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _chatHeader() {
    final scheme = Theme.of(context).colorScheme;
    final deps = widget.dependencies;
    final count = widget.messages.where((m) => m.kind != 'log').length;
    return Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12)),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              SizedBox(width: context.space(4)),
            ],
            widget.avatar ??
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ThemeRoles.wellFill(context),
                    borderRadius: BorderRadius.circular(
                      AppShape.controlOf(context),
                    ),
                  ),
                  child: Text(
                    widget.room.isEmpty ? 'R' : widget.room[0].toUpperCase(),
                    style: TextStyle(
                      fontSize: context.text.lead,
                      fontWeight: context.weight(700),
                      color: ThemeRoles.selectedInk(context),
                    ),
                  ),
                ),
            SizedBox(width: context.space(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.lead,
                      fontWeight: context.weight(700),
                    ),
                  ),
                  SizedBox(height: context.space(2)),
                  if (widget.threadTitle.isNotEmpty)
                    Text(
                      context.l10n.thread(widget.threadTitle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                        color: scheme.primary,
                      ),
                    )
                  else
                    Text(
                      widget.subtitle ??
                          (count == 0 ? appL10n.data('Live room') : appL10n.messagesCountPlural(count)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            ..._roomTools(
              deps,
              compact: !_roomToolsFit(deps, constraints.maxWidth),
            ),
            ...widget.headerActions,
          ],
        ),
      ),
    );
  }
}
