part of '../free_desk.dart';

/// Board items.
mixin _FreeDeskBoardItems on _FreeDeskBase {
  Set<String> _ids() => {
    for (final w in c.state.windows) w.id,
    for (final i in c.state.items) i.id,
  };

  void _changed() {
    if (!mounted) return;
    final now = _ids();
    if (!c.loaded) {
      _known = now;
      _settled = false;
    } else if (!_settled) {
      _settled = true;
      _known = now;
    } else {
      final fresh = now.difference(_known).difference(_madeHere);
      if (fresh.isNotEmpty && _viewport != Size.zero) {
        final view = _visibleWorld();
        final seen = [
          for (final w in c.state.windows)
            if (fresh.contains(w.id)) w.rect,
          for (final i in c.state.items)
            if (fresh.contains(i.id) && i.isBox) i.rect,
        ];
        if (seen.any((r) => !view.overlaps(r))) _offscreenNew = true;
      }
      _known = now;
    }
    _selected.removeWhere((id) => c.itemById(id) == null);
    if (_editing != null && c.itemById(_editing!) == null) _editing = null;
    setState(() {});
  }

  // --- what is on the board ---------------------------------------------------

  @override
  List<DeskItem> get _items => [
    for (final i in c.state.items) _live[i.id] ?? i,
  ];

  @override
  Rect _windowRect(DeskWindow w) => _liveWindows[w.id] ?? w.rect;

  @override
  Rect? _boundsOf(DeskItem i) {
    if (i.isArrow) return _arrowOf(i)?.path.getBounds();
    return i.rect;
  }

  BoardTarget? _target(String ref) {
    final item = _live[ref] ?? c.itemById(ref);
    if (item != null) {
      return item.isBox
          ? BoardTarget(item.rect, shape: item.isShape ? item.shape : 'rect')
          : null;
    }
    final w = c.state.windows.where((w) => w.id == ref).firstOrNull;
    return w == null ? null : BoardTarget(_windowRect(w));
  }

  @override
  ArrowShape? _arrowOf(DeskItem a) => arrowShape(a, _target);

  /// The box or window under [p], front-most first, as an arrow end.
  @override
  ({String ref, Rect rect})? _boxAt(Offset p) {
    final stack = <(int, String, Rect)>[
      for (final i in _items)
        if (i.isBox) (i.z, i.id, i.rect),
      for (final w in c.state.windows)
        if (!c.isMinimized(w.id)) (w.z, w.id, _windowRect(w)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final e in stack) {
      if (e.$3.inflate(2).contains(p)) return (ref: e.$2, rect: e.$3);
    }
    return null;
  }

  /// The arrow or stroke closest to [p] (within a few pixels), if any.
  @override
  DeskItem? _lineAt(Offset p) {
    final reach = 8 / _scale;
    final lines = [
      for (final i in _items)
        if (i.isArrow || i.isStroke) i,
    ]..sort((a, b) => b.z.compareTo(a.z));
    for (final i in lines) {
      final d = i.isArrow
          ? _arrowOf(i)?.distanceTo(p) ?? double.infinity
          : distanceToPolyline(p, i.points);
      if (d <= reach + (i.width > 0 ? i.width / 2 : 1.5)) return i;
    }
    return null;
  }

  // --- tools -----------------------------------------------------------------

  @override
  String _colorFor(String kind) =>
      _color ??
      switch (kind) {
        DeskItemKind.note => 'yellow',
        DeskItemKind.shape => 'blue',
        DeskItemKind.arrow => 'gray',
        _ => 'black',
      };
}
