import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../shared/app_dependencies.dart';
import '../data/gadgets_api.dart';
import 'gadget_tile.dart';
import 'gadgets_controller.dart';
import 'gadgets_panel.dart';

/// Opens the gadget manager from [anchor] (the edge handle): a frosted
/// bottom sheet on compact widths, a floating panel beside the handle on
/// wider screens.
Future<void> showGadgetManager(
  BuildContext anchor, {
  required AppDependencies dependencies,
  required GadgetsController controller,
  required GlobalKey<NavigatorState> navigatorKey,
  required BuildContext hostContext,
}) {
  final size = MediaQuery.sizeOf(anchor);
  const panelHeight = 600.0;
  // Beside the handle, vertically centred on it, kept on screen by the
  // picker's layout.
  final box = anchor.findRenderObject();
  Offset? point;
  if (box is RenderBox && box.hasSize && box.attached) {
    final centre = box.localToGlobal(box.size.center(Offset.zero));
    point = Offset(size.width, centre.dy - panelHeight / 2);
  }
  unawaited(controller.refresh());
  // The edge handle lives above the navigator; sheets/panels need a
  // context that has the navigator as an ancestor.
  final nav = navigatorKey.currentContext ?? hostContext;
  return showAppPicker<void>(
    context: nav,
    anchorPoint: point,
    maxWidth: 440,
    maxHeight: math.min(panelHeight, size.height - 24),
    isScrollControlled: true,
    builder: (_) => GadgetManager(
      dependencies: dependencies,
      controller: controller,
      hostContext: nav,
    ),
  );
}

enum _Filter { all, onScreen, minimised }

/// Manages the person's App UI gadgets in one place: the universal gadgets
/// of their account and the gadgets of the workspace they are in. Each one
/// can be put on screen, minimised (off screen, kept here), or (for its
/// owner) removed. Only people remove gadgets; agents only create them.
class GadgetManager extends StatefulWidget {
  const GadgetManager({
    super.key,
    required this.dependencies,
    required this.controller,
    required this.hostContext,
  });

  final AppDependencies dependencies;
  final GadgetsController controller;
  final BuildContext hostContext;

  @override
  State<GadgetManager> createState() => _GadgetManagerState();
}

class _GadgetManagerState extends State<GadgetManager> {
  _Filter _filter = _Filter.all;

  GadgetsController get _c => widget.controller;

  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';

  /// A gadget's state on screen. Page gadgets of a space have no gadget.
  GadgetMode? _mode(GadgetInfo p) =>
      _isPage(p) ? null : _c.layoutOf(p.id).mode;

  bool _isPage(GadgetInfo p) =>
      !p.appWide && p.placement == GadgetPlacement.page;

  bool _passes(GadgetInfo p) => switch (_filter) {
        _Filter.all => true,
        _Filter.onScreen => _mode(p) == GadgetMode.open,
        _Filter.minimised => _mode(p) == GadgetMode.docked,
      };

  void _openPage(GadgetInfo p) {
    Navigator.of(context).maybePop();
    final host = widget.hostContext;
    if (!host.mounted) return;
    unawaited(
        openGadgetPage(host, widget.dependencies, p, spaceId: _c.spaceId));
  }

  Future<void> _remove(GadgetInfo p) async {
    final messenger = ScaffoldMessenger.maybeOf(widget.hostContext);
    try {
      await _c.remove(p.id);
      messenger?.showSnackBar(SnackBar(content: Text('${p.name} removed')));
    } catch (e) {
      messenger?.showSnackBar(
          SnackBar(content: Text(context.l10n.couldNotRemove(p.name, e))));
    }
  }

  void _minimiseAll() {
    for (final p in _c.manageable) {
      if (_mode(p) == GadgetMode.open) _c.dock(p.id);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _c,
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final all = _c.manageable;
    final universal = [for (final p in all) if (p.appWide && _passes(p)) p];
    final space = [for (final p in all) if (!p.appWide && _passes(p)) p];
    final open =
        all.where((p) => _mode(p) == GadgetMode.open).length;
    final docked =
        all.where((p) => _mode(p) == GadgetMode.docked).length;

    final children = <Widget>[
      if (_c.error != null && all.isEmpty)
        Notice(
          icon: AppIcons.cloudOff,
          title: context.l10n.couldNotLoadYourGadgets,
          body: '${_c.error}',
          action: FilledButton.tonal(
              onPressed: () => _c.refresh(force: true),
              child: Text(context.l10n.retry)),
        )
      else if (all.isEmpty && !_c.loading)
        Notice(
          icon: AppIcons.spark,
          title: context.l10n.noGadgetsYet,
          body:
              context.l10n.askYourDecillionAssistantOrAn,
        )
      else if (universal.isEmpty && space.isEmpty)
        Notice(
          icon: AppIcons.funnelX,
          title: context.l10n.nothing(_filterLabel(_filter).toLowerCase()),
          body: context.l10n.tryAnotherFilterToSeeThe,
        ),
      if (universal.isNotEmpty) ...[
        GadgetSectionLabel(
            icon: AppIcons.globe,
            label: context.l10n.universal,
            hint: context.l10n.yourAccountEverywhere),
        for (final p in universal) _tile(p),
      ],
      if (space.isNotEmpty) ...[
        GadgetSectionLabel(
            icon: AppIcons.boxes,
            label: context.l10n.thisWorkspace,
            hint: context.l10n.sharedWithItsMembers),
        for (final p in space) _tile(p),
      ],
    ];

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(18, 14, 10, 6)),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: context.iconWellDecoration(size: 40),
                child: Icon(AppIcons.puzzle,
                    size: context.iconSize(20), color: scheme.primary),
              ),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.gadgets,
                        style: TextStyle(
                            fontSize: context.text.heading,
                            fontWeight: context.weight(700),
                            letterSpacing: -.2)),
                    SizedBox(height: context.space(2)),
                    Text(
                      all.isEmpty
                          ? context.l10n.madeForYouInCreatorMode
                          : context.l10n.onScreenMinimised(open, docked),
                      style: TextStyle(
                          fontSize: context.text.small, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (open > 0)
                IconButton(
                  tooltip: context.l10n.minimiseAll,
                  onPressed: _minimiseAll,
                  icon: Icon(AppIcons.minimize2, size: context.iconSize(19)),
                ),
              _c.loading
                  ? Padding(
                      padding: context.insets(const EdgeInsets.all(12)),
                      child: const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : IconButton(
                      tooltip: context.l10n.refresh,
                      onPressed: () => unawaited(_c.refresh(force: true)),
                      icon: Icon(AppIcons.refreshCw, size: context.iconSize(20)),
                    ),
            ]),
          ),
          if (all.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 14)),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: context.insets(const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 4)),
                      child: ChoiceChip(
                        label: Text(_filterLabel(f)),
                        selected: _filter == f,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                ],
              ),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(
                  context.space(12), context.space(4), context.space(12), context.space(16) + MediaQuery.paddingOf(context).bottom),
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  static String _filterLabel(_Filter f) => switch (f) {
        _Filter.all => appL10n.all,
        _Filter.onScreen => appL10n.onScreen,
        _Filter.minimised => appL10n.minimised,
      };

  Widget _tile(GadgetInfo p) {
    final mode = _mode(p);
    return GadgetTile(
      gadget: p,
      mode: mode,
      mine: p.ownerId == _me,
      onPrimary: () {
        if (mode == null) {
          _openPage(p);
        } else if (mode == GadgetMode.open) {
          _c.dock(p.id);
        } else {
          _c.open(p.id);
        }
      },
      onMinimise: mode == null || mode == GadgetMode.docked
          ? null
          : () => _c.dock(p.id),
      onOpenPage: () => _openPage(p),
      onRemove: () => _remove(p),
    );
  }
}

