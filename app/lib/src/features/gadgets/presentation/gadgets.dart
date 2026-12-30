import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../data/gadgets_api.dart';

part 'gadgets.freezed.dart';

/// How a gadget is shown on its surface.
enum GadgetMode {
  /// Minimised: off screen, listed in the gadgets manager to bring back.
  docked,

  /// Expanded floating window on the surface.
  open,
}

/// Where one floating gadget is on the current screen.
@freezed
abstract class GadgetLayout with _$GadgetLayout {
  const factory GadgetLayout({
    @Default(GadgetMode.docked) GadgetMode mode,
    @Default(Offset.zero) Offset offset,
    @Default(Size(200, 240)) Size size,
  }) = _GadgetLayout;
}

/// The person's gadgets and where they are on the screen: those of their
/// account, and those of the space on screen ([spaceId]).
@freezed
abstract class Gadgets with _$Gadgets {
  const factory Gadgets({
    @Default([]) List<GadgetInfo> listed,
    @Default({}) Map<String, GadgetLayout> layout,
    @Default('') String spaceId,
    @Default(false) bool loading,
    Object? error,
  }) = _Gadgets;

  const Gadgets._();

  /// Account-scoped gadgets: universal floating gadgets.
  List<GadgetInfo> get universal => [
    for (final g in listed)
      if (g.appWide && !g.removed) g,
  ];

  List<GadgetInfo> get _ofSpace => [
    for (final g in listed)
      if (!g.appWide && !g.removed && g.spaceId == spaceId) g,
  ];

  /// Every gadget the person can manage here: the universal ones first, then
  /// the space's.
  List<GadgetInfo> get manageable => [...universal, ..._ofSpace];

  /// The space's floating gadgets: all but those that are a page of their
  /// own. They share one layer over the left panel, the chat and the desk;
  /// [GadgetPlacement] only hints their size.
  List<GadgetInfo> get spaceFloaters => [
    for (final g in _ofSpace)
      if (g.placement != GadgetPlacement.page) g,
  ];

  GadgetLayout layoutOf(String id) => layout[id] ?? const GadgetLayout();
  bool isOpen(String id) => layoutOf(id).mode == GadgetMode.open;
}

final gadgetsApiProvider = Provider<GadgetsApi>((ref) => GadgetsApi.of(ref.watch(tootiServiceProvider)));

final gadgetsProvider = NotifierProvider<GadgetsNotifier, Gadgets>(GadgetsNotifier.new);

/// Keeps [Gadgets] as the node has them.
class GadgetsNotifier extends Notifier<Gadgets> {
  LiveReader? _reader;

  /// Every gadget id this person's listings have shown, and the scopes whose
  /// first listing has landed (`''` is the account, else a space id). A gadget
  /// first seen in a scope already listed was made while the person was here,
  /// so it floats open; the first listing of a scope only restores what
  /// already exists, docked (layout lives in memory, not on the node).
  final Set<String> _seen = {};
  final Set<String> _listed = {};
  int _epoch = 0;

  /// The on-screen surfaces showing a space's gadgets, oldest first: the
  /// newest decides the space (a direct chat floating over a workspace), and
  /// when it goes the one under it takes over again.
  final List<GadgetsLease> _leases = [];

  @override
  Gadgets build() {
    // Another person (or none): their first listing is a restore, not news.
    ref
      ..listen(accountIdProvider, (_, _) {
        _seen.clear();
        _listed.clear();
        _epoch++;
        state = Gadgets(spaceId: state.spaceId);
        unawaited(refresh(force: true));
      })
      ..onDispose(() => _reader?.close());
    unawaited(Future.microtask(attach));
    return const Gadgets();
  }

  /// Claims the gadgets for [spaceId] while a surface showing that space's
  /// gadgets is on screen. Surfaces take a lease when they mount and
  /// [GadgetsLease.release] it when they go, never from `build`, where two
  /// surfaces of different spaces would retarget each other every frame.
  GadgetsLease lease(String spaceId) {
    final lease = GadgetsLease._(this, spaceId);
    _leases.add(lease);
    attach(spaceId: spaceId);
    return lease;
  }

  void _release(GadgetsLease lease) {
    final wasCurrent = _leases.isNotEmpty && identical(_leases.last, lease);
    _leases.remove(lease);
    if (!ref.mounted || !wasCurrent) return;
    attach(spaceId: _leases.isEmpty ? '' : _leases.last.spaceId);
  }

  /// Shows the gadgets of [spaceId]; with none, only the account's.
  void attach({String spaceId = ''}) {
    if (!ref.mounted) return;
    final changed = spaceId != state.spaceId;
    if (_reader != null && !changed) return;
    if (changed) state = state.copyWith(spaceId: spaceId);
    _reader?.close();
    _reader = LiveReader(
      ref.read(liveProvider),
      LiveInterest(const {'gadgets'}, space: spaceId),
      refresh,
      unheard: const Duration(seconds: 12),
    );
    unawaited(refresh(force: true));
  }

  /// Lists them again; [force] says so on screen.
  Future<void> refresh({bool force = false}) async {
    if (!ref.mounted || ref.read(accountIdProvider).isEmpty) return;
    final epoch = ++_epoch;
    if (force) state = state.copyWith(loading: true);
    try {
      final space = state.spaceId;
      final list = await ref.read(gadgetsApiProvider).list(spaceId: space);
      if (!ref.mounted || epoch != _epoch) return;
      state = state.copyWith(
        listed: list,
        layout: {
          for (final g in list)
            if (!g.removed) g.id: state.layout[g.id] ?? _firstLayout(g),
        },
        loading: false,
        error: null,
      );
      _seen.addAll([
        for (final g in list)
          if (!g.removed) g.id,
      ]);
      _listed.addAll(['', space]);
    } catch (e) {
      if (ref.mounted && epoch == _epoch) state = state.copyWith(loading: false, error: e);
    }
  }

  GadgetLayout _firstLayout(GadgetInfo g) {
    final isNew =
        !_seen.contains(g.id) &&
        _listed.contains(g.appWide ? '' : g.spaceId) &&
        // A space's page gadget opens as a route of its own, never floats.
        (g.appWide || g.placement != GadgetPlacement.page);
    return GadgetLayout(
      mode: isNew ? GadgetMode.open : GadgetMode.docked,
      size: switch (g.placement) {
        // Compact like a phone's home-screen widgets, not desk windows.
        GadgetPlacement.page => const Size(320, 420),
        GadgetPlacement.desk => const Size(220, 260),
        GadgetPlacement.rail => const Size(160, 200),
        GadgetPlacement.chat => const Size(180, 220),
      },
    );
  }

  void _lay(String id, GadgetLayout Function(GadgetLayout) change) {
    final now = state.layoutOf(id), next = change(now);
    if (next != now) state = state.copyWith(layout: {...state.layout, id: next});
  }

  void open(String id) => _lay(id, (l) => l.copyWith(mode: GadgetMode.open));

  void dock(String id) => _lay(id, (l) => l.copyWith(mode: GadgetMode.docked));

  void move(String id, Offset offset) => _lay(id, (l) => l.copyWith(offset: offset));

  Future<void> remove(String id) async {
    await ref.read(gadgetsApiProvider).remove(id);
    await refresh(force: true);
  }
}

/// A surface's claim on the gadgets for its space ([GadgetsNotifier.lease]).
class GadgetsLease {
  GadgetsLease._(this._gadgets, this.spaceId);

  final GadgetsNotifier _gadgets;
  final String spaceId;
  bool _released = false;

  /// Gives them back to the surface under this one (once).
  void release() {
    if (_released) return;
    _released = true;
    _gadgets._release(this);
  }
}
