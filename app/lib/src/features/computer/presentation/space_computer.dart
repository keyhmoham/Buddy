import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/computer.dart';

part 'space_computer.freezed.dart';

/// A space's computer as every screen showing it sees it.
@freezed
abstract class SpaceComputer with _$SpaceComputer {
  const factory SpaceComputer({
    /// As the node last described it.
    @Default(ComputerInfo()) ComputerInfo last,
    @Default(false) bool loaded,

    /// The node could not be reached the last time.
    Object? error,

    /// What this screen asked for and waits on, shown at once.
    ComputerState? asked,
  }) = _SpaceComputer;

  const SpaceComputer._();

  ComputerInfo get info => asked == null ? last : last.withState(asked!);
  ComputerState get state => info.state;
  bool get awake => state == ComputerState.awake;
}

/// Follows a space's computer, whoever changes it, and wakes, stops or
/// replaces it.
class SpaceComputerNotifier extends Notifier<SpaceComputer> {
  SpaceComputerNotifier(this.space);

  final String space;

  /// Some changes are announced by nobody: its provider ends the machine, or
  /// the wallet that pays for it is empty.
  static const _lookAgain = Duration(minutes: 1);

  BuddyService get _service => ref.read(buddyServiceProvider);

  @override
  SpaceComputer build() {
    final reader = LiveReader(
      ref.watch(liveProvider),
      LiveInterest(const {'computer'}, space: space),
      _read,
      unheard: const Duration(seconds: 15),
    );
    final again = Timer.periodic(_lookAgain, (_) {
      if (state.awake) unawaited(reader.refresh());
    });
    ref
      ..onDispose(again.cancel)
      ..onDispose(reader.close);
    unawaited(Future.microtask(reader.refresh));
    return const SpaceComputer();
  }

  Future<void> _read() async {
    try {
      final info = await _service.computer(space);
      if (ref.mounted) _show(info);
    } catch (e) {
      if (ref.mounted) state = state.copyWith(error: e, loaded: true);
    }
  }

  void _show(ComputerInfo info) {
    // The desktop does not outlive the computer it ran on.
    if (info.state != ComputerState.awake) ref.invalidate(computerDesktopProvider(space));
    state = state.copyWith(last: info, loaded: true, error: null);
  }

  Future<void> _operate(String operation, ComputerState shown) async {
    state = state.copyWith(asked: shown);
    try {
      final info = await _service.computer(space, operation: operation);
      if (ref.mounted) _show(info);
    } finally {
      if (ref.mounted) state = state.copyWith(asked: null);
    }
  }

  Future<void> wake() => _operate('provision', ComputerState.waking);

  /// Its files stay, its programs stop.
  Future<void> sleep() => _operate('sleep', ComputerState.sleeping);

  /// Builds it again from the current image; its files stay.
  Future<void> replace() {
    ref.invalidate(computerDesktopProvider(space));
    return _operate('replace', ComputerState.replacing);
  }

  /// Someone looks at its desktop or a page of it: that counts as use.
  Future<void> keepAwake() => _service.keepComputerAwake(space).then((_) {}, onError: (_) {});
}

final spaceComputerProvider = NotifierProvider.autoDispose.family<SpaceComputerNotifier, SpaceComputer, String>(
  SpaceComputerNotifier.new,
);

/// The desktop of an awake computer, started when it is first shown and kept
/// until the computer sleeps. Invalidate it to connect again.
final computerDesktopProvider = FutureProvider.family<ComputerDesktop, String>(
  (ref, space) => ref.watch(buddyServiceProvider).startDesktop(space),
  retry: (_, _) => null,
);

/// The pages published from a space's computer, read again when it changes:
/// an agent may have published one as it worked.
final previewsProvider = AsyncNotifierProvider.autoDispose.family<Previews, List<PublishedPreview>, String>(
  Previews.new,
);

class Previews extends AsyncNotifier<List<PublishedPreview>> {
  Previews(this.space);

  final String space;

  @override
  Future<List<PublishedPreview>> build() {
    ref.watch(spaceComputerProvider(space).select((c) => c.last.rev));
    return ref.watch(buddyServiceProvider).previews(space);
  }

  Future<PublishedPreview> publish(int port, {String title = ''}) async {
    final published = await ref.read(buddyServiceProvider).publishPreview(space, port, title: title);
    if (ref.mounted) ref.invalidateSelf();
    return published;
  }

  Future<void> remove(PublishedPreview preview) async {
    await ref.read(buddyServiceProvider).removePreview(preview.id);
    if (!ref.mounted) return;
    state = AsyncData([
      for (final p in state.value ?? const <PublishedPreview>[])
        if (p.id != preview.id) p,
    ]);
  }
}
