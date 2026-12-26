part of '../room_chat.dart';

/// Lays out the whole thread in one pass so the scroll extent is exact
/// before the first paint. A lazy estimate would place the list, then
/// glide as the real height arrives.
const _messageCacheExtent = 10000000.0;

/// The id of the chronologically oldest message, for detecting prepends.
String? _oldestId(List<RoomMessage> messages) {
  if (messages.isEmpty) return null;
  var oldest = messages.first;
  for (final m in messages) {
    final c = m.createdAt.compareTo(oldest.createdAt);
    if (c < 0 || (c == 0 && m.id.compareTo(oldest.id) < 0)) oldest = m;
  }
  return oldest.id;
}

/// Keeps the place in the conversation.
mixin _RoomChatScrolling on _RoomChatBase {
  /// Persists the current offset so a later visit to this room restores it.
  void _persistScroll([String? spaceId, String? roomId]) {
    if (!_chatScroll.hasClients) return;
    // Do not overwrite a saved session with a half-restored / unloaded list.
    if (!_didRestore && _restore != null) return;
    final pos = _chatScroll.position;
    final nearBottom = pos.maxScrollExtent - pos.pixels < 160;
    _pinToBottom = nearBottom;
    RoomChatScrollStore.save(
      spaceId ?? widget.spaceId,
      roomId ?? widget.roomId,
      RoomChatScroll(
        offset: pos.pixels,
        nearBottom: nearBottom,
        maxExtent: pos.maxScrollExtent,
      ),
    );
  }

  void _onScroll() {
    if (!_chatScroll.hasClients) return;
    _persistScroll();
    if (widget.onLoadOlder == null || !widget.hasMore || widget.loadingOlder) {
      return;
    }
    // Near the top of an oldest→newest list: ask for the previous page.
    if (_chatScroll.position.pixels <= 80) widget.onLoadOlder!();
  }

  void _reveal(String id) {
    if (!mounted) return;
    setState(() {
      _revealed = id;
      _reveals++;
      _pinToBottom = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _revealedKey.currentContext;
      if (row != null) unawaited(Scrollable.ensureVisible(row, alignment: .35));
    });
  }

  /// Offset to apply during layout, before paint, so messages appear where
  /// they belong. Null leaves the current offset alone.
  ///
  /// [jumpTo] runs after the frame and starts a ballistic activity, which
  /// shows the thread scrolling into place as it loads. Correcting here is
  /// the first paint.
  @override
  double? instantOffset({
    required double oldPixels,
    required double oldMax,
    required double minExtent,
    required double maxExtent,
    required bool userDragging,
    bool firstLayout = false,
  }) {
    if (_shiftForPrepend && !userDragging) {
      _shiftForPrepend = false;
      return (oldPixels + (maxExtent - oldMax)).clamp(minExtent, maxExtent);
    }
    final saved = _restore;
    if (!_didRestore && saved != null && widget.messages.isNotEmpty) {
      _didRestore = true;
      _pinToBottom = saved.nearBottom;
      _shiftForPrepend = false;
      if (saved.nearBottom) return maxExtent;
      return saved.offsetFor(maxExtent).clamp(minExtent, maxExtent);
    }
    // Follow the live end only while the list is actually resting there (or
    // on its first layout). "Near the bottom" is not enough: a wheel or
    // trackpad step is not a drag, so snapping back from a small scroll up
    // would undo it on the next layout and the list would feel stuck.
    final atBottom = firstLayout || oldPixels >= oldMax - 0.5;
    if (_pinToBottom && !userDragging && atBottom) return maxExtent;
    if (!userDragging && (oldPixels < minExtent || oldPixels > maxExtent)) {
      return oldPixels.clamp(minExtent, maxExtent);
    }
    return null;
  }

  /// Tells listeners the list is already at [instantOffset]'s target. The
  /// correction itself does not notify, so a collapsing header still learns
  /// the real offset without a scroll animation.
  @override
  void noteInstantCorrection() {
    if (_announceScheduled) return;
    _announceScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announceScheduled = false;
      if (!mounted || !_chatScroll.hasClients) return;
      _persistScroll();
      final pixels = _chatScroll.position.pixels;
      if (widget.onLoadOlder != null &&
          widget.hasMore &&
          !widget.loadingOlder &&
          pixels <= 80) {
        widget.onLoadOlder!();
      }
      final context = _chatScroll.position.context.notificationContext;
      if (context == null || !context.mounted) return;
      ScrollUpdateNotification(
        metrics: _chatScroll.position.copyWith(),
        context: context,
        scrollDelta: 0,
      ).dispatch(context);
    });
  }
}
