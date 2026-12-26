part of '../chat_page.dart';

/// Desk.
mixin _ChatPageDesk on _ChatPageBase {
  /// Phones keep Desk and Chat as tabs. A wide window puts the desk beside
  /// the chat, the way a workspace room does.
  @override
  bool get _showDualTabs => chat.direct && _hasDesk && !_deskBeside;

  String get _deskKey => '${chat.spaceId}/${chat.roomId}';

  /// Something is on the desk and the person has not put it away (until something new is put on it).
  bool get _deskWanted =>
      _desk.hasContent && !FeatureVisibility.hidden(FeatureVisibility.desk, _deskKey, _desk.state.version);

  void _deskChanged() {
    final has = _deskWanted;
    if (has == _hasDesk || !mounted) return;
    setState(() {
      _hasDesk = has;
      if (!has) _surface = 1;
    });
  }

  /// The Work and Routines entries of the bar follow what the room has.
  void _chromeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void _hideDesk() {
    FeatureVisibility.hide(FeatureVisibility.desk, _deskKey, _desk.state.version);
    _hint(context.l10n.hiddenUntilSomethingNew);
  }

  /// Loads this direct chat's desk. Safe to call again: the same room is a no-op.
  void _bindDesk() {
    if (!chat.direct || chat.spaceId.isEmpty) return;
    _desk.attach(chat.spaceId, chat.roomId);
  }

  @override
  void _selectSurface(int value) {
    if (_surface == value) return;
    setState(() => _surface = value);
  }
}
