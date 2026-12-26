part of '../free_desk.dart';

/// Where the board is looked at from, and how close.
mixin _FreeDeskViewport on _FreeDeskBase {
  // --- coordinates -----------------------------------------------------------

  @override
  Offset _toWorld(Offset screen) => (screen - _pan) / _scale;

  @override
  Offset _toScreen(Offset world) => world * _scale + _pan;

  @override
  Rect _toScreenRect(Rect r) =>
      Rect.fromPoints(_toScreen(r.topLeft), _toScreen(r.bottomRight));

  @override
  bool get _narrow => _viewport != Size.zero && _viewport.width < _narrowBoard;

  @override
  double get _bottomBand => _narrow ? _bottomBandNarrow : _bottomBandWide;

  @override
  Rect _visibleWorld() => Rect.fromPoints(
    _toWorld(Offset.zero),
    _toWorld(Offset(_viewport.width, _viewport.height - _bottomBand)),
  );

  void _glideStep() {
    final p = _panTween, s = _scaleTween;
    if (p == null || s == null) return;
    final t = Curves.easeInOutCubic.transform(_glide.value);
    setState(() {
      _pan = p.transform(t);
      _scale = s.transform(t);
    });
  }

  @override
  void _glideTo(Offset pan, double scale) {
    _panTween = Tween(begin: _pan, end: pan);
    _scaleTween = Tween(begin: _scale, end: scale);
    _glide.forward(from: 0);
  }

  /// Zooms by [factor] about the screen point [about].
  @override
  void _zoomAt(double factor, Offset about) {
    final next = (_scale * factor).clamp(_minScale, _maxScale).toDouble();
    final world = _toWorld(about);
    setState(() {
      _scale = next;
      _pan = about - world * next;
    });
  }

  @override
  void _zoomBy(double factor) => _zoomAt(
    factor,
    Offset(_viewport.width / 2, (_viewport.height - _bottomBand) / 2),
  );

  /// Shows everything: the cards, the notes and the rest.
  @override
  void _fit() {
    final rects = [
      for (final w in c.state.windows)
        if (!c.isMinimized(w.id)) _windowRect(w),
      for (final i in _items) ?_boundsOf(i),
    ];
    final all = boundsOf(rects);
    _offscreenNew = false;
    if (all == null) {
      _glideTo(Offset(0, widget.topInset), 1);
      return;
    }
    const pad = 48.0;
    final area = Size(
      math.max(120, _viewport.width - pad * 2),
      math.max(120, _viewport.height - widget.topInset - _bottomBand - pad),
    );
    final scale = math
        .min(1.0, math.min(area.width / all.width, area.height / all.height))
        .clamp(_minScale, _maxScale)
        .toDouble();
    final pan = Offset(
      _viewport.width / 2 - all.center.dx * scale,
      widget.topInset + (_viewport.height - widget.topInset - _bottomBand) / 2 -
          all.center.dy * scale,
    );
    _glideTo(pan, scale);
  }

  @override
  void _reveal(Rect r) {
    final pan = Offset(
      _viewport.width / 2 - r.center.dx * _scale,
      widget.topInset +
          (_viewport.height - widget.topInset - _bottomBand) / 2 -
          r.center.dy * _scale,
    );
    _glideTo(pan, _scale);
  }
}
