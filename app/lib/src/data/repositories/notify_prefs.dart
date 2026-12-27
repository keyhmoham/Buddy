import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/models/chat_summary.dart';
import '../providers.dart';

part 'notify_prefs.freezed.dart';

/// What the person is told of while the app is closed: the kinds that are off,
/// and the people and spaces they muted.
@freezed
abstract class NotifyPrefs with _$NotifyPrefs {
  const factory NotifyPrefs({
    @Default({}) Set<String> off,
    @Default({}) Set<String> mutedPeers,
    @Default({}) Set<String> mutedSpaces,
  }) = _NotifyPrefs;

  factory NotifyPrefs.fromJson(Map<String, dynamic> j) {
    Set<String> ids(Object? list) => {
      if (list is List)
        for (final id in list) '$id',
    };
    final kinds = j['categories'];
    return NotifyPrefs(
      off: {
        if (kinds is Map)
          for (final e in kinds.entries)
            if (e.value == false) '${e.key}',
      },
      mutedPeers: ids(j['muted_peers']),
      mutedSpaces: ids(j['muted_spaces']),
    );
  }
}

final notifyPrefsProvider = AsyncNotifierProvider<NotifyPrefsNotifier, NotifyPrefs>(NotifyPrefsNotifier.new);

class NotifyPrefsNotifier extends AsyncNotifier<NotifyPrefs> {
  @override
  Future<NotifyPrefs> build() async {
    ref
      ..watch(accountIdProvider)
      ..follow(const {'notification_prefs'});
    return NotifyPrefs.fromJson(await ref.watch(buddyServiceProvider).notifyPrefs());
  }

  /// Turns one kind of notification on or off.
  Future<void> setKind(String kind, {required bool on}) => _change(
    (now) => now.copyWith(off: _with(now.off, kind, !on)),
    () => ref.read(buddyServiceProvider).notifySet(category: kind, enabled: on),
  );

  /// Turns the notifications of [chat] off or on.
  Future<void> mute(ChatSummary chat, {required bool muted}) => _change(
    (now) => chat.direct
        ? now.copyWith(mutedPeers: _with(now.mutedPeers, chat.peer?.id ?? '', muted))
        : now.copyWith(mutedSpaces: _with(now.mutedSpaces, chat.spaceId, muted)),
    () => ref.read(buddyServiceProvider).setMuted(chat, muted),
  );

  static Set<String> _with(Set<String> ids, String id, bool on) => on ? {...ids, id} : ids.difference({id});

  /// Shows the change at once; it goes back when the node refuses, which this
  /// throws.
  Future<void> _change(NotifyPrefs Function(NotifyPrefs now) change, Future<void> Function() send) async {
    final before = state;
    state = AsyncData(change(before.value ?? const NotifyPrefs()));
    try {
      await send();
      // The rest is not known yet.
      if (!before.hasValue && ref.mounted) ref.invalidateSelf();
    } catch (_) {
      if (ref.mounted) state = before;
      rethrow;
    }
  }
}
