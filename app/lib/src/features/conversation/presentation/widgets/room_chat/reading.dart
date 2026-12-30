part of '../room_chat.dart';

/// Says that the chat was read, and only when it was: the end of the list is on
/// screen, in a page that is on top, in an app the person is using. The ticks of
/// everyone else are made of this.
mixin _RoomChatReading on _RoomChatBase {
  /// The newest message of someone else that [RoomChat.onRead] was called for,
  /// and the one it is still to be called for.
  String _told = '';
  String? _untold;

  bool _onTop = true;
  late final AppLifecycleListener _app;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onResume: _tellRead);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Neither under another page, nor behind another tab.
    _onTop = TickerMode.valuesOf(context).enabled && Visibility.of(context);
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  /// Takes the [messages] that are about to be shown, the oldest first.
  void _toldUpTo(List<RoomMessage> messages) {
    if (widget.onRead == null) return;
    final newest = messages.reversed.where((m) => !_isMine(m)).firstOrNull?.id ?? '';
    _untold = newest.isEmpty || newest == _told ? null : newest;
    if (_untold != null) WidgetsBinding.instance.addPostFrameCallback((_) => _tellRead());
  }

  @override
  void _tellRead() {
    final newest = _untold;
    if (newest == null || !mounted || !_onTop || !_atEnd) return;
    final app = WidgetsBinding.instance.lifecycleState;
    if (app != null && app != AppLifecycleState.resumed) return;
    _untold = null;
    _told = newest;
    unawaited(
      widget.onRead!().catchError((_) {
        if (_told == newest) _told = '';
        _untold ??= newest;
      }),
    );
  }
}
