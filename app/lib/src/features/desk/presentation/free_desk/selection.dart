part of '../free_desk.dart';

/// Selection.
mixin _FreeDeskSelection on _FreeDeskBase {
  // --- selection actions -------------------------------------------------------

  List<DeskItem> get _selection => [
    for (final id in _selected)
      if (c.itemById(id) != null) _live[id] ?? c.itemById(id)!,
  ];

  void _change(DeskItem Function(DeskItem) f) {
    final next = {for (final i in _selection) i.id: f(i)};
    unawaited(c.updateItems(next));
  }

  void _delete() {
    if (_selected.isEmpty) return;
    final ids = [..._selected];
    setState(_selected.clear);
    unawaited(c.removeItems(ids));
  }

  void _duplicate() {
    final copies = [
      for (final i in _selection)
        if (!i.isArrow) i.shifted(const Offset(24, 24)),
    ];
    if (copies.isEmpty) return;
    final ids = c.addItems(copies);
    _madeHere.addAll(ids);
    setState(() {
      _selected
        ..clear()
        ..addAll(ids);
    });
  }

  void _front() {
    for (final id in _selected) {
      unawaited(c.frontItem(id));
    }
  }

  // --- keys --------------------------------------------------------------------

  bool get _typing {
    final focus = FocusManager.instance.primaryFocus;
    return _editing != null ||
        (focus?.context?.findAncestorWidgetOfExactType<EditableText>() !=
            null) ||
        focus?.context?.widget is EditableText;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _typing) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (ctrl) {
      if (key == LogicalKeyboardKey.keyZ) {
        unawaited(shift ? c.redo() : c.undo());
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyY) {
        unawaited(c.redo());
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyD) {
        _duplicate();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyA) {
        setState(() => _selected.addAll([for (final i in _items) i.id]));
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      if (_selected.isEmpty) return KeyEventResult.ignored;
      _delete();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _selected.clear();
        _tool = BoardTool.select;
      });
      return KeyEventResult.handled;
    }
    final label = key.keyLabel.toUpperCase();
    for (final t in BoardTool.values) {
      if (t.key == label) {
        _setTool(t);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Future<void> _commitWindow(String id) async {
    final r = _liveWindows[id];
    c.endInteraction();
    if (r == null) return;
    await c.move(
      id,
      Rect.fromLTWH(
        r.left.roundToDouble(),
        r.top.roundToDouble(),
        r.width.roundToDouble(),
        r.height.roundToDouble(),
      ),
    );
    if (mounted) setState(() => _liveWindows.remove(id));
  }

  // --- selection chrome (screen space) ----------------------------------------

  List<Widget> _chrome(ColorScheme scheme) {
    final sel = _selection;
    if (sel.isEmpty || _tool != BoardTool.select || _editing != null) {
      return const [];
    }
    final out = <Widget>[];
    Rect? union;
    for (final i in sel) {
      final r = _boundsOf(i);
      if (r == null) continue;
      final s = _toScreenRect(r);
      union = union == null ? s : union.expandToInclude(s);
      if (i.isBox || i.isStroke) {
        out.add(
          Positioned.fromRect(
            rect: s.inflate(3),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.primary, width: 1.5),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        );
      }
    }
    if (union == null) return out;
    if (sel.length == 1) {
      final one = sel.first;
      if (one.isBox) {
        out.addAll(_resizeHandles(one, scheme));
      } else if (one.isArrow) {
        out.addAll(_endHandles(one, scheme));
      }
    }
    final selectionBar = BoardContextBar(
      items: sel,
      onChange: _change,
      onDelete: _delete,
      onDuplicate: _duplicate,
      onFront: _front,
      onLabel: () {
        if (sel.length == 1 && sel.first.isArrow) {
          unawaited(_editLabel(sel.first));
        }
      },
    );
    final bar = Positioned(
      left: (union.center.dx - 180).clamp(
        8.0,
        math.max(8.0, _viewport.width - 368),
      ),
      top: union.top - 54 < widget.topInset + 4
          ? math.min(union.bottom + 14, _viewport.height - _bottomBand - 50)
          : union.top - 54,
      child: _narrow
          // A phone may be narrower than the bar: it scrolls sideways.
          ? ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _viewport.width - 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: selectionBar,
              ),
            )
          : selectionBar,
    );
    out.add(bar);
    return out;
  }

  List<Widget> _resizeHandles(DeskItem it, ColorScheme scheme) {
    final s = _toScreenRect(it.rect);
    final spots = <(Alignment, Offset, MouseCursor)>[
      (Alignment.topLeft, s.topLeft, SystemMouseCursors.resizeUpLeft),
      (Alignment.topCenter, s.topCenter, SystemMouseCursors.resizeUp),
      (Alignment.topRight, s.topRight, SystemMouseCursors.resizeUpRight),
      (Alignment.centerLeft, s.centerLeft, SystemMouseCursors.resizeLeft),
      (Alignment.centerRight, s.centerRight, SystemMouseCursors.resizeRight),
      (Alignment.bottomLeft, s.bottomLeft, SystemMouseCursors.resizeDownLeft),
      (Alignment.bottomCenter, s.bottomCenter, SystemMouseCursors.resizeDown),
      (Alignment.bottomRight, s.bottomRight, SystemMouseCursors.resizeDownRight),
    ];
    return [
      for (final (align, at, cursor) in spots)
        _handle(
          key: ValueKey('resize-${align.x.toInt()}-${align.y.toInt()}'),
          at: at,
          cursor: cursor,
          scheme: scheme,
          onStart: () {
            _resizeBase = it.rect;
            _resizeAcc = Offset.zero;
            c.beginInteraction();
          },
          onUpdate: (d) {
            _resizeAcc += d / _scale;
            setState(() => _live[it.id] = it.copyWith(rect: _resized(_resizeBase, align, _resizeAcc)));
          },
          onEnd: () {
            c.endInteraction();
            final next = _live.remove(it.id);
            if (next != null) unawaited(c.updateItem(next));
            setState(() {});
          },
        ),
    ];
  }

  /// [base] with the edges [align] names moved by [d].
  Rect _resized(Rect base, Alignment align, Offset d) {
    var l = base.left, t = base.top, r = base.right, b = base.bottom;
    if (align.x < 0) l = math.min(l + d.dx, r - 48);
    if (align.x > 0) r = math.max(r + d.dx, l + 48);
    if (align.y < 0) t = math.min(t + d.dy, b - 32);
    if (align.y > 0) b = math.max(b + d.dy, t + 32);
    return Rect.fromLTRB(l, t, r, b);
  }

  List<Widget> _endHandles(DeskItem arrow, ColorScheme scheme) {
    final shape = _arrowOf(arrow);
    if (shape == null) return const [];
    Widget end(bool isFrom, Offset at) {
      final base = _toScreen(at);
      return _handle(
        key: ValueKey(isFrom ? 'arrow-from' : 'arrow-to'),
        at: base,
        cursor: SystemMouseCursors.precise,
        scheme: scheme,
        round: true,
        onBegin: () {
          _resizeAcc = Offset.zero;
          _endBase = base;
        },
        onStart: c.beginInteraction,
        onUpdate: (d) {
          _resizeAcc += d;
          final p = _toWorld(_endBase + _resizeAcc);
          final box = _boxAt(p);
          final e = box != null && box.ref != arrow.id
              ? DeskEnd(ref: box.ref)
              : DeskEnd(point: p);
          final cur = _live[arrow.id] ?? arrow;
          setState(() {
            _snap = box?.rect;
            _live[arrow.id] = isFrom
                ? cur.copyWith(from: e)
                : cur.copyWith(to: e);
          });
        },
        onEnd: () {
          c.endInteraction();
          final next = _live.remove(arrow.id);
          _resizeAcc = Offset.zero;
          _snap = null;
          if (next != null) unawaited(c.updateItem(next));
          setState(() {});
        },
      );
    }

    return [end(true, shape.start), end(false, shape.end)];
  }

  Widget _handle({
    required Key key,
    required Offset at,
    required MouseCursor cursor,
    required ColorScheme scheme,
    required VoidCallback onStart,
    required ValueChanged<Offset> onUpdate,
    required VoidCallback onEnd,
    VoidCallback? onBegin,
    bool round = false,
  }) {
    const size = 14.0;
    return Positioned(
      key: key,
      left: at.dx - size,
      top: at.dy - size,
      width: size * 2,
      height: size * 2,
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (_) {
            onBegin?.call();
            onStart();
          },
          onPanUpdate: (d) => onUpdate(d.delta),
          onPanEnd: (_) => onEnd(),
          onPanCancel: onEnd,
          child: Center(
            child: Container(
              width: size - 2,
              height: size - 2,
              decoration: BoxDecoration(
                color: scheme.surface,
                shape: round ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: round ? null : BorderRadius.circular(3),
                border: Border.all(color: scheme.primary, width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
