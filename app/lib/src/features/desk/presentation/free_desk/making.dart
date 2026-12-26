part of '../free_desk.dart';

/// Making.
mixin _FreeDeskMaking on _FreeDeskBase {
  @override
  void _setTool(BoardTool t) {
    if (_editing != null) return;
    setState(() {
      _tool = t;
      if (t != BoardTool.select) _selected.clear();
    });
  }

  void _after(String id) {
    _madeHere.add(id);
    setState(() {
      _tool = BoardTool.select;
      _selected
        ..clear()
        ..add(id);
    });
  }

  @override
  void _makeNote(Offset p) {
    final id = c.addItem(
      DeskItem(
        id: '',
        kind: DeskItemKind.note,
        rect: Rect.fromCenter(center: p, width: 200, height: 140),
        color: _colorFor(DeskItemKind.note),
      ),
    );
    _after(id);
    setState(() => _editing = id);
  }

  @override
  void _makeText(Offset p) {
    final id = c.addItem(
      DeskItem(
        id: '',
        kind: DeskItemKind.text,
        rect: Rect.fromLTWH(p.dx - 20, p.dy - 14, 200, 32),
        text: context.l10n.text,
        color: _colorFor(DeskItemKind.text),
      ),
    );
    _after(id);
    setState(() => _editing = id);
  }

  @override
  void _makeShape(Rect r) {
    final id = c.addItem(
      DeskItem(
        id: '',
        kind: DeskItemKind.shape,
        rect: r,
        shape: _shape,
        fill: 'soft',
        color: _colorFor(DeskItemKind.shape),
      ),
    );
    _after(id);
  }

  @override
  void _makeArrow(DeskEnd from, DeskEnd to) {
    final id = c.addItem(
      DeskItem(
        id: '',
        kind: DeskItemKind.arrow,
        from: from,
        to: to,
        head: 'arrow',
        tail: 'none',
        dash: 'solid',
        path: 'straight',
        width: 2,
        color: _colorFor(DeskItemKind.arrow),
      ),
    );
    _after(id);
  }

  @override
  void _makeStroke(List<Offset> points) {
    final pts = thinStroke(points);
    if (pts.length < 2) return;
    final id = c.addItem(
      DeskItem(
        id: '',
        kind: DeskItemKind.stroke,
        rect: boundsOf([for (final p in pts) Rect.fromPoints(p, p)])!,
        points: pts,
        color: _colorFor(DeskItemKind.stroke),
        width: 3,
      ),
    );
    _madeHere.add(id);
  }

  Future<void> _finishEdit(String id, String text) async {
    final it = c.itemById(id);
    setState(() => _editing = null);
    if (it == null) return;
    if (it.isText && text.trim().isEmpty) {
      await c.removeItems([id]);
      return;
    }
    if (text == it.text) return;
    var rect = it.rect;
    if (it.isText) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: boardFontSize(it), height: 1.3),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width);
      rect = Rect.fromLTWH(rect.left, rect.top, rect.width, tp.height + 4);
    }
    await c.updateItem(it.copyWith(text: text, rect: rect));
  }

  @override
  Future<void> _editLabel(DeskItem arrow) async {
    final controller = TextEditingController(text: arrow.text);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.arrowLabel),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: context.l10n.whatTheArrowMeans),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || !mounted) return;
    final cur = c.itemById(arrow.id);
    if (cur != null && cur.text != text) await c.updateItem(cur.copyWith(text: text));
  }
}
