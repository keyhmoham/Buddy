part of '../free_desk.dart';

/// Bars.
mixin _FreeDeskBars on _FreeDeskBase {
  // --- bars --------------------------------------------------------------------

  Widget _bars(BuildContext context, List<DeskWindow> windows) {
    final tools = BoardToolbar(
      tool: _tool,
      onTool: _setTool,
      shape: _shape,
      onShape: (s) => setState(() => _shape = s),
      color: _color ?? 'gray',
      onColor: (v) => setState(() => _color = v),
      apps: _appsMenu(windows),
    );
    final history = _pill(context, [
      BoardBarButton(
        key: const ValueKey('board-undo'),
        icon: AppIcons.undo2,
        tooltip: context.l10n.undoCtrlZ,
        onPressed: c.canUndo ? () => unawaited(c.undo()) : null,
      ),
      BoardBarButton(
        key: const ValueKey('board-redo'),
        icon: AppIcons.redo2,
        tooltip: context.l10n.redoCtrlShiftZ,
        onPressed: c.canRedo ? () => unawaited(c.redo()) : null,
      ),
    ]);
    final narrow = _narrow;
    final reset = InkWell(
      key: const ValueKey('board-zoom-reset'),
      customBorder: context.style.shapeOf(context.corners(12)),
      onTap: () => _glideTo(Offset(0, widget.topInset), 1),
      child: Tooltip(
        message: context.l10n.resetZoom,
        child: SizedBox(
          width: 44,
          height: 40,
          child: Center(
            child: Text(
              '${(_scale * 100).round()}%',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ),
      ),
    );
    final fit = BoardBarButton(
      key: const ValueKey('board-fit'),
      icon: AppIcons.expand,
      tooltip: context.l10n.showEverything,
      onPressed: _fit,
    );
    // A phone zooms with two fingers: its pill keeps the level (tap to
    // reset) and Show everything, not the − / + of a mouse.
    final zoom = _pill(context, [
      if (!narrow)
        BoardBarButton(
          key: const ValueKey('board-zoom-out'),
          icon: AppIcons.minus,
          tooltip: context.l10n.zoomOut,
          onPressed: () => _zoomBy(1 / 1.25),
        ),
      reset,
      if (!narrow)
        BoardBarButton(
          key: const ValueKey('board-zoom-in'),
          icon: AppIcons.plus,
          tooltip: context.l10n.zoomIn,
          onPressed: () => _zoomBy(1.25),
        ),
      fit,
    ]);
    // The switch back to the grid and what the host adds (the call button),
    // at the right end, one gap apart.
    final ends = [
      if (widget.layoutSwitch != null) widget.layoutSwitch!,
      if (widget.trailing != null) widget.trailing!,
    ];
    Widget row(List<Widget> items) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          items[i],
        ],
      ],
    );
    final offscreen = _offscreenNew
        ? Positioned(
            top: widget.topInset + 10,
            left: 0,
            right: 0,
            child: Center(
              child: ActionChip(
                key: const ValueKey('board-new-offscreen'),
                avatar: Icon(AppIcons.spark, size: context.iconSize(16)),
                label: Text(
                  narrow
                      ? context.l10n.newOutOfViewShow
                      : context.l10n.newOnTheBoardOutOf,
                ),
                onPressed: _fit,
              ),
            ),
          )
        : null;
    if (narrow) {
      // On a phone: undo and zoom on the left and the switch and the call
      // button on the right of one row, and under it the tools by
      // themselves (a little smaller if the screen is narrower than they
      // are, so all of them show). Margins and gaps follow the compact
      // window's 16 / 8.
      return Positioned.fill(
        child: Stack(
          children: [
            Positioned(
              left: _edge,
              right: _edge,
              bottom: _edge,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    key: const ValueKey('board-controls-row'),
                    children: [
                      history,
                      const SizedBox(width: _gap),
                      zoom,
                      const Spacer(),
                      row(ends),
                    ],
                  ),
                  const SizedBox(height: _gap),
                  FittedBox(
                    key: const ValueKey('board-toolbar-fit'),
                    fit: BoxFit.scaleDown,
                    child: tools,
                  ),
                ],
              ),
            ),
            ?offscreen,
          ],
        ),
      );
    }
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: Center(child: tools),
          ),
          Positioned(left: 12, bottom: 14, child: history),
          Positioned(right: 12, bottom: 14, child: row([zoom, ...ends])),
          ?offscreen,
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, List<Widget> children) => Material(
    elevation: 2,
    color: context.surfaceColor(SurfaceRole.overlay),
    shape: StadiumBorder(side: context.surfaceEdge(SurfaceRole.overlay)),
    child: Padding(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 4, vertical: 2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );

  /// The windows on the board: bring one into view, or back from minimized.
  Widget _appsMenu(List<DeskWindow> shown) {
    final all = c.state.windows;
    final pins = c.state.pins;
    return PopupMenuButton<Object>(
      key: const ValueKey('board-apps'),
      tooltip: context.l10n.appsOnThisBoard,
      icon: Icon(
        AppIcons.miniApps,
        size: context.iconSize(20),
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onSelected: (v) {
        if (v is DeskWindow) {
          c.restore(v.id);
          unawaited(c.raise(v.id));
          _reveal(_windowRect(v));
        } else if (v is DeskPin) {
          unawaited(c.openPin(v));
        }
      },
      itemBuilder: (_) => [
        if (all.isEmpty && pins.isEmpty)
          PopupMenuItem<Object>(
            enabled: false,
            child: Text(context.l10n.noAppsYetAskAnAgent),
          ),
        for (final w in all)
          PopupMenuItem<Object>(
            value: w,
            child: Row(
              children: [
                Icon(
                  c.isMinimized(w.id)
                      ? AppIcons.appWindow
                      : AppIcons.appWindow,
                  size: context.iconSize(18),
                ),
                SizedBox(width: context.space(10)),
                Flexible(
                  child: Text(
                    w.label.isEmpty ? context.l10n.window : w.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        if (pins.isNotEmpty) const PopupMenuDivider(),
        for (final p in pins)
          PopupMenuItem<Object>(
            value: p,
            child: Row(
              children: [
                Icon(AppIcons.pin, size: context.iconSize(18)),
                SizedBox(width: context.space(10)),
                Flexible(
                  child: Text(
                    context.l10n.openNamed(p.label.isEmpty ? context.l10n.pinnedApp : p.label),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
