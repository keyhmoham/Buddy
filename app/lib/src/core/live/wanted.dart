/// What the person asked the node to change and it has not agreed to yet, by
/// what it is about: a pin, a mute, how far a chat is read.
///
/// The copy the node gave is never touched to show such a change early: who
/// shows it lays the wanted value over the copy, so a list that is read
/// meanwhile cannot bring the old value back, and a refusal has nothing to
/// undo.
class Wanted<K, V extends Object> {
  /// [_show] is called whenever a wanted value came or went.
  Wanted(this._show);

  final void Function() _show;
  final Map<K, _Ask<V>> _asks = {};

  /// What is wanted of [key]; null once the node agreed or refused.
  V? operator [](K key) => _asks[key]?.value;

  /// Everything that is wanted.
  Map<K, V> get all => {for (final MapEntry(:key, :value) in _asks.entries) key: value.value};

  /// Asks for [value] through [send] and calls [agreed] with it once the node
  /// took it, for the copy to have it. Throws when the node refuses.
  ///
  /// One ask of a [key] is under way at a time. Another one made meanwhile is
  /// sent after it, and of several only the last, so the node always ends with
  /// what the person chose last.
  Future<void> ask(
    K key,
    V value, {
    required Future<void> Function(V value) send,
    required void Function(V value) agreed,
  }) {
    final running = _asks[key];
    if (running != null) {
      running
        ..value = value
        ..turn += 1;
      _show();
      return running.done;
    }
    final ask = _asks[key] = _Ask(value);
    _show();
    return ask.done = _send(key, ask, send, agreed);
  }

  Future<void> _send(K key, _Ask<V> ask, Future<void> Function(V) send, void Function(V) agreed) async {
    bool stands() => identical(_asks[key], ask);
    try {
      for (var turn = -1; turn != ask.turn && stands();) {
        turn = ask.turn;
        final value = ask.value;
        try {
          await send(value);
          if (stands()) agreed(value);
        } catch (_) {
          // Something else is wanted by now: whether that is refused counts.
          if (turn == ask.turn) rethrow;
        }
      }
    } finally {
      if (stands()) {
        _asks.remove(key);
        _show();
      }
    }
  }

  /// Forgets everything asked: another person is signed in.
  void clear() => _asks.clear();
}

class _Ask<V> {
  _Ask(this.value);
  V value;
  int turn = 0;
  late Future<void> done;
}
