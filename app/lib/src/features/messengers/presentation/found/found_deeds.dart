import 'package:flutter/foundation.dart';

import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_find.dart';

/// What the person did to posts and people since they were read, shown at once wherever the same one stands (a list, its own
/// page) and taken back when the network refuses.
class FoundDeeds extends ChangeNotifier {
  FoundDeeds(this._finder);
  final MessengerFinder _finder;
  final Map<String, bool> _now = {};
  final Map<String, int> _replies = {};
  final Set<String> _busy = {}, _gone = {}, _joined = {};
  bool _disposed = false;

  static String _id(FoundAt f) => '${f.source.key}\n${f.hit.id}';
  static String _key(FoundAt f, String act) => '${_id(f)}\n$act';

  bool did(FoundAt f, String act) => _now[_key(f, act)] ?? f.hit.did.contains(act);

  /// Following a private account is a request until they answer it.
  bool requested(FoundAt f) =>
      did(f, FoundActs.follow) &&
      (f.hit.did.contains(FoundActs.requested) || (f.hit.private && !f.hit.did.contains(FoundActs.follow)));

  /// The network's count, with what the person did after it was counted.
  int count(FoundAt f, String act) {
    final told = switch (act) {
      FoundActs.like => f.hit.likes,
      FoundActs.repost => f.hit.reposts,
      _ => f.hit.replies + (_replies[_id(f)] ?? 0),
    };
    final n = told + (did(f, act) ? 1 : 0) - (f.hit.did.contains(act) ? 1 : 0);
    return n < 0 ? 0 : n;
  }

  /// A post the person deleted.
  bool gone(FoundAt f) => _gone.contains(_id(f));

  /// A channel or group the person is in, or joined since it was found.
  bool isIn(FoundAt f) => f.hit.joined || _joined.contains(_id(f));

  void joined(FoundAt f) {
    _joined.add(_id(f));
    _tell();
  }

  void replied(FoundAt f) {
    _replies.update(_id(f), (n) => n + 1, ifAbsent: () => 1);
    _tell();
  }

  /// Does [act] or takes it back. The answer is why it failed, empty when it did not.
  Future<String> toggle(FoundAt f, String act) async {
    final key = _key(f, act);
    if (!_busy.add(key)) return '';
    final delete = act == FoundActs.delete;
    final on = delete || !did(f, act);
    final before = _now[key];
    if (!delete) {
      _now[key] = on;
      _tell();
    }
    try {
      await _finder.actOnFound(f.source.platform, f.source.login, f.hit.id, act, on: on);
      if (delete) {
        _gone.add(_id(f));
        _tell();
      }
      return '';
    } on GatewayException catch (e) {
      if (!delete) {
        before == null ? _now.remove(key) : _now[key] = before;
        _tell();
      }
      return e.message;
    } finally {
      _busy.remove(key);
    }
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
