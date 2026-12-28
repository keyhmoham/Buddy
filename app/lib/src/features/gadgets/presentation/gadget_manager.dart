import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../data/gadgets_api.dart';
import 'gadget_tile.dart';
import 'gadgets.dart';
import 'gadgets_panel.dart';

/// Opens the gadget manager from [anchor] (the edge handle): a frosted
/// bottom sheet on compact widths, a floating panel beside the handle on
/// wider screens.
Future<void> showGadgetManager(
  BuildContext anchor, {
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
  unawaited(anchor.read(gadgetsProvider.notifier).refresh());
  // The edge handle lives above the navigator; sheets/panels need a
  // context that has the navigator as an ancestor.
  final nav = navigatorKey.currentContext ?? hostContext;
  return showAppPicker<void>(
    context: nav,
    anchorPoint: point,
    maxWidth: 440,
    maxHeight: math.min(panelHeight, size.height - 24),
    isScrollControlled: true,
    builder: (_) => GadgetManager(hostContext: nav),
  );
}

enum _Filter { all, onScreen, minimised }

/// Manages the person's App UI gadgets in one place: the universal gadgets
/// of their account and the gadgets of the workspace they are in. Each one
/// can be put on screen, minimised (off screen, kept here), or (for its
/// owner) removed. Only people remove gadgets; agents only create them.
class GadgetManager extends ConsumerStatefulWidget {
  const GadgetManager({super.key, required this.hostContext});
  final BuildContext hostContext;

  @override
  ConsumerState<GadgetManager> createState() => _GadgetManagerState();
}

class _GadgetManagerState extends ConsumerState<GadgetManager> {
  _Filter _filter = _Filter.all;

  /// What is on screen, as of the last build.
  late Gadgets _gadgets;
  GadgetsNotifier get _notifier => ref.read(gadgetsProvider.notifier);

  String get _me => ref.read(accountIdProvider);

  /// A gadget's state on screen. Page gadgets of a space have no gadget.
  GadgetMode? _mode(GadgetInfo p) => _isPage(p) ? null : _gadgets.layoutOf(p.id).mode;

  bool _isPage(GadgetInfo p) => !p.appWide && p.placement == GadgetPlacement.page;

  bool _passes(GadgetInfo p) => switch (_filter) {
    _Filter.all => true,
    _Filter.onScreen => _mode(p) == GadgetMode.open,
    _Filter.minimised => _mode(p) == GadgetMode.docked,
  };

  void _openPage(GadgetInfo p) {
    Navigator.of(context).maybePop();
    final host = widget.hostContext;
    if (!host.mounted) return;
    unawaited(openGadgetPage(host, p, spaceId: _gadgets.spaceId));
  }

  Future<void> _remove(GadgetInfo p) async {
    final messenger = widget.hostContext.messenger;
    try {
      await _notifier.remove(p.id);
      messenger('${p.name} removed');
    } catch (e) {
      messenger(appL10n.couldNotRemove(p.name, errorText(e)));
    }
  }

  void _minimiseAll() {
    for (final p in _gadgets.manageable) {
      if (_mode(p) == GadgetMode.open) _notifier.dock(p.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    _gadgets = ref.watch(gadgetsProvider);
    final all = _gadgets.manageable;
    final universal = [
      for (final p in all)
        if (p.appWide && _passes(p)) p,
    ];
    final space = [
      for (final p in all)
        if (!p.appWide && _passes(p)) p,
    ];
    final open = all.where((p) => _mode(p) == GadgetMode.open).length;
    final docked = all.where((p) => _mode(p) == GadgetMode.docked).length;

    final l = context.l10n;
    final nothing = _gadgets.error != null && all.isEmpty
        ? NothingHere(
            icon: AppIcons.cloudOff,
            title: l.couldNotLoadYourGadgets,
            text: errorText(_gadgets.error!),
            below: Center(
              child: RowButton(label: l.retry, onPressed: () => _notifier.refresh(force: true)),
            ),
          )
        : all.isEmpty && !_gadgets.loading
        ? NothingHere(icon: AppIcons.spark, title: l.noGadgetsYet, text: l.askYourDecillionAssistantOrAn)
        : universal.isEmpty && space.isEmpty && all.isNotEmpty
        ? NothingHere(
            icon: AppIcons.funnelX,
            title: l.nothing(_filterLabel(_filter).toLowerCase()),
            text: l.tryAnotherFilterToSeeThe,
          )
        : null;
    final children = <Widget>[
      ?nothing,
      for (final (name, gadgets) in [(l.yourAccountEverywhere, universal), (l.thisWorkspace, space)])
        if (gadgets.isNotEmpty) ...[
          SectionTitle(name),
          ListCard(children: [for (final p in gadgets) _tile(p)]),
        ],
    ];

    final top = [
      Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 8)),
        child: PanelHeader(
          title: l.gadgets,
          subtitle: all.isEmpty ? l.madeForYouInCreatorMode : l.onScreenMinimised(open, docked),
          actions: [
            if (open > 0) RoundAction(icon: AppIcons.minimize2, tooltip: l.minimiseAll, onPressed: _minimiseAll),
            RoundAction(
              icon: AppIcons.refreshCw,
              tooltip: l.refresh,
              onPressed: _gadgets.loading ? null : () => unawaited(_notifier.refresh(force: true)),
            ),
          ],
        ),
      ),
      if (all.isNotEmpty)
        Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
          child: SegmentedTabBar(
            labels: [for (final f in _Filter.values) _filterLabel(f)],
            selectedIndex: _filter.index,
            onTap: (i) => setState(() => _filter = _Filter.values[i]),
          ),
        ),
    ];
    // The sheet hugs a short list, so there the top is part of the list.
    final inSheet = AppSheetScope.inBottomSheetOf(context);
    final side = context.space(16);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!inSheet) ...top,
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.only(bottom: context.space(16) + MediaQuery.paddingOf(context).bottom),
              children: [
                if (inSheet) ...top,
                Padding(
                  padding: EdgeInsets.fromLTRB(side, context.space(4), side, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ],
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
          _notifier.dock(p.id);
        } else {
          _notifier.open(p.id);
        }
      },
      onOpenPage: () => _openPage(p),
      onRemove: () => _remove(p),
    );
  }
}
