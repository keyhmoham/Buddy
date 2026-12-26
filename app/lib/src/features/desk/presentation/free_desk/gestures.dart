part of '../free_desk.dart';

/// Gestures.
mixin _FreeDeskGestures on _FreeDeskBase {
  // --- the canvas gestures ----------------------------------------------------

  void _beginPan(Offset focal) {
    _mode = _Mode.pan;
    _startScale = _scale;
    _focalWorld = _toWorld(focal);
  }

  void _onScaleStart(ScaleStartDetails d) {
    if (_editing != null) {
      _keys.requestFocus(); // ends the edit; the words are kept
      return;
    }
    _glide.stop();
    _anchor = _cursorAt = _toWorld(
      d.pointerCount == 1 ? _downAt : d.localFocalPoint,
    );
    if (d.pointerCount > 1 || _tool == BoardTool.hand) {
      _beginPan(d.localFocalPoint);
      return;
    }
    switch (_tool) {
      case BoardTool.select:
        final hit = _lineAt(_anchor);
        if (hit != null) {
          if (!_selected.contains(hit.id)) {
            setState(() {
              if (!HardwareKeyboard.instance.isShiftPressed) _selected.clear();
              _selected.add(hit.id);
            });
          }
          _beginMove();
        } else {
          _mode = _Mode.marquee;
          if (!HardwareKeyboard.instance.isShiftPressed) {
            setState(_selected.clear);
          }
        }
      case BoardTool.shape:
        _mode = _Mode.shape;
      case BoardTool.arrow:
        _mode = _Mode.arrow;
        final box = _boxAt(_anchor);
        _arrowFrom = box == null
            ? DeskEnd(point: _anchor)
            : DeskEnd(ref: box.ref);
        _snap = box?.rect;
      case BoardTool.pen:
        _mode = _Mode.pen;
        _pen = [_anchor];
      default:
        _mode = _Mode.none;
    }
    setState(() {});
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_editing != null) return;
    if (d.pointerCount > 1 && _mode != _Mode.pan) {
      _startScale = _scale / (d.scale == 0 ? 1 : d.scale);
      _mode = _Mode.pan;
      _focalWorld = _toWorld(d.localFocalPoint);
    }
    final here = _toWorld(d.localFocalPoint);
    switch (_mode) {
      case _Mode.pan:
        final next = (_startScale * d.scale)
            .clamp(_minScale, _maxScale)
            .toDouble();
        setState(() {
          _scale = next;
          _pan = d.localFocalPoint - _focalWorld * next;
        });
      case _Mode.marquee:
        setState(() => _cursorAt = here);
      case _Mode.move:
        _moveDelta = here - _anchor;
        setState(() {
          for (final e in _moveBase.entries) {
            _live[e.key] = e.value.shifted(_moveDelta);
          }
        });
      case _Mode.shape:
        setState(() => _cursorAt = here);
      case _Mode.arrow:
        final box = _boxAt(here);
        setState(() {
          _cursorAt = here;
          _snap = box?.rect;
        });
      case _Mode.pen:
        if ((here - _pen.last).distance * _scale >= 2) {
          setState(() {
            _pen.add(here);
            _cursorAt = here;
          });
        }
      case _Mode.none:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    final mode = _mode;
    _mode = _Mode.none;
    switch (mode) {
      case _Mode.marquee:
        final m = Rect.fromPoints(_anchor, _cursorAt);
        if (m.width > 3 || m.height > 3) {
          setState(() {
            for (final i in _items) {
              final r = _boundsOf(i);
              if (r != null && r.overlaps(m)) _selected.add(i.id);
            }
          });
        }
      case _Mode.move:
        _endMove();
      case _Mode.shape:
        final r = Rect.fromPoints(_anchor, _cursorAt);
        if (r.width >= 24 && r.height >= 24) _makeShape(r);
      case _Mode.arrow:
        final from = _arrowFrom;
        final box = _boxAt(_cursorAt);
        final to = box == null
            ? DeskEnd(point: _cursorAt)
            : DeskEnd(ref: box.ref);
        if (from != null &&
            (_cursorAt - _anchor).distance > 12 &&
            !(from.stuck && from.ref == to.ref)) {
          _makeArrow(from, to);
        }
      case _Mode.pen:
        _makeStroke(_pen);
      case _Mode.pan:
      case _Mode.none:
        break;
    }
    setState(() {
      _pen = [];
      _snap = null;
      _arrowFrom = null;
    });
  }

  void _onBgTap(TapUpDetails d) {
    if (_editing != null) {
      _keys.requestFocus(); // ends the edit; the words are kept
      return;
    }
    final p = _toWorld(d.localPosition);
    // A second tap close to the first, soon after: a double click. (Not a
    // double-tap recognizer: it would make every single tap wait for it.)
    final now = DateTime.now();
    final double_ =
        _tool == BoardTool.select &&
        now.difference(_lastTapAt) < const Duration(milliseconds: 350) &&
        (d.localPosition - _lastTapPos).distance < 24;
    _lastTapAt = now;
    _lastTapPos = d.localPosition;
    if (double_) {
      _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);
      _onBgDoubleTap(p);
      return;
    }
    switch (_tool) {
      case BoardTool.select:
        final hit = _lineAt(p);
        setState(() {
          if (HardwareKeyboard.instance.isShiftPressed && hit != null) {
            _selected.contains(hit.id)
                ? _selected.remove(hit.id)
                : _selected.add(hit.id);
          } else {
            _selected
              ..clear()
              ..addAll([?hit?.id]);
          }
        });
      case BoardTool.note:
        _makeNote(p);
      case BoardTool.text:
        _makeText(p);
      case BoardTool.shape:
        _makeShape(Rect.fromCenter(center: p, width: 160, height: 100));
      default:
        break;
    }
  }

  void _onBgDoubleTap(Offset p) {
    if (_tool != BoardTool.select || _editing != null) return;
    final line = _lineAt(p);
    if (line != null && line.isArrow) {
      unawaited(_editLabel(line));
      return;
    }
    if (line == null) _makeNote(p);
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      final s = event as PointerScrollEvent;
      final zoom =
          HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed;
      if (zoom) {
        _zoomAt(math.exp(-s.scrollDelta.dy / 320), s.localPosition);
      } else {
        final shift = HardwareKeyboard.instance.isShiftPressed;
        setState(
          () => _pan -= shift
              ? Offset(s.scrollDelta.dy, 0)
              : s.scrollDelta,
        );
      }
    });
  }

  MouseCursor get _cursor => switch (_tool) {
    BoardTool.hand =>
      _mode == _Mode.pan ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
    BoardTool.select => SystemMouseCursors.basic,
    _ => SystemMouseCursors.precise,
  };

  // --- moving things -----------------------------------------------------------

  void _beginMove() {
    _moveBase = {
      for (final id in _selected)
        if (c.itemById(id) case final DeskItem i) id: i,
    };
    if (_moveBase.isEmpty) return;
    _moveDelta = Offset.zero;
    _mode = _Mode.move;
    c.beginInteraction();
  }

  void _endMove() {
    // A pan that never started (a plain tap) ends nothing.
    if (_moveBase.isEmpty) return;
    _mode = _Mode.none;
    c.endInteraction();
    final next = {..._live};
    _live.clear();
    if (_moveDelta.distance > 0) unawaited(c.updateItems(next));
    _moveBase = {};
    if (mounted) setState(() {});
  }

  void _itemDragStart(DeskItem it) {
    if (!_selected.contains(it.id)) {
      setState(() {
        if (!HardwareKeyboard.instance.isShiftPressed) _selected.clear();
        _selected.add(it.id);
      });
    }
    _anchor = Offset.zero;
    _beginMove();
  }

  void _itemDragUpdate(Offset worldDelta) {
    _moveDelta += worldDelta;
    setState(() {
      for (final e in _moveBase.entries) {
        _live[e.key] = e.value.shifted(_moveDelta);
      }
    });
  }

  void _tapItem(DeskItem it) {
    if (_editing != null && _editing != it.id) return;
    setState(() {
      if (HardwareKeyboard.instance.isShiftPressed) {
        _selected.contains(it.id)
            ? _selected.remove(it.id)
            : _selected.add(it.id);
      } else {
        _selected
          ..clear()
          ..add(it.id);
      }
    });
    unawaited(c.frontItem(it.id));
  }
}
