import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/live/live_event.dart';
import '../../core/live/wanted.dart';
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

  const NotifyPrefs._();

  /// Whether the person muted [chat].
  bool mutes(ChatSummary chat) => (chat.direct ? mutedPeers : mutedSpaces).contains(chat.id);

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
  /// The choices as the node has them, and when it last agreed to one: what
  /// was asked for before that does not have it yet.
  NotifyPrefs? _known;
  DateTime? _agreedAt;

  /// What was chosen and the node has not agreed to yet.
  late final _chosen = Wanted<_Choice, bool>(_show);

  @override
  Future<NotifyPrefs> build() {
    ref.watch(accountIdProvider);
    final first = Completer<NotifyPrefs>();
    ref.keepRead(
      () async {
        final asked = DateTime.now();
        try {
          final read = NotifyPrefs.fromJson(await ref.read(buddyServiceProvider).notifyPrefs());
          if (!ref.mounted) return;
          if (_agreedAt == null || !asked.isBefore(_agreedAt!)) _known = read;
          first.isCompleted ? _show() : first.complete(_shown);
        } catch (e, at) {
          // What was read before still stands.
          if (!first.isCompleted) first.completeError(e, at);
        }
      },
      const LiveInterest({'notification_prefs'}),
      unheard: const Duration(minutes: 1),
    );
    return first.future;
  }

  NotifyPrefs get _shown {
    var prefs = _known ?? const NotifyPrefs();
    for (final MapEntry(key: choice, value: on) in _chosen.all.entries) {
      prefs = choice.over(prefs, on);
    }
    return prefs;
  }

  void _show() {
    if (ref.mounted) state = AsyncData(_shown);
  }

  /// Turns one kind of notification on or off.
  Future<void> setKind(String kind, {required bool on}) => _choose(
    (what: _What.kind, id: kind),
    on: on,
    send: (on) => ref.read(buddyServiceProvider).notifySet(category: kind, enabled: on),
  );

  /// Turns the notifications of [chat] off or on.
  Future<void> mute(ChatSummary chat, {required bool muted}) => _choose(
    (what: chat.direct ? _What.peer : _What.space, id: chat.id),
    on: !muted,
    send: (on) => ref.read(buddyServiceProvider).setMuted(chat, !on),
  );

  /// Shows the choice at once; the node's word is shown again when it refuses,
  /// which this throws.
  Future<void> _choose(_Choice choice, {required bool on, required Future<void> Function(bool on) send}) => _chosen.ask(
    choice,
    on,
    send: send,
    agreed: (on) {
      _agreedAt = DateTime.now();
      if (_known case final known?) _known = choice.over(known, on);
    },
  );
}

/// Something that can be told of or not: a kind of notification, a person or a
/// space.
enum _What { kind, peer, space }

typedef _Choice = ({_What what, String id});

extension on _Choice {
  /// [prefs] with this one [on], or off.
  NotifyPrefs over(NotifyPrefs prefs, bool on) {
    Set<String> off(Set<String> ids) => on ? ids.difference({id}) : {...ids, id};
    return switch (what) {
      _What.kind => prefs.copyWith(off: off(prefs.off)),
      _What.peer => prefs.copyWith(mutedPeers: off(prefs.mutedPeers)),
      _What.space => prefs.copyWith(mutedSpaces: off(prefs.mutedSpaces)),
    };
  }
}
