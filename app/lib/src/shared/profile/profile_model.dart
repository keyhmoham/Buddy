import 'package:flutter/foundation.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/error_text.dart';
import '../../domain/models/gateway_exception.dart';

/// Nobody and nothing has the name a profile was opened with.
class ProfileNotFound implements Exception {
  const ProfileNotFound();

  @override
  String toString() => appL10n.notFound;
}

/// What a profile page knows and can do, without a word or a widget: the data
/// it read, whether it is reading or changing something, and why that failed.
///
/// Each kind of profile has one (a person of a messenger, an account, a space
/// and so on); [ProfilePage] loads it and draws what is made of it.
abstract class ProfileModel extends ChangeNotifier {
  bool _busy = false;
  bool _gone = false;
  String _error = '';

  /// There is enough to draw the page.
  bool get ready;

  /// A change is on its way: no other can start.
  bool get busy => _busy;

  /// Why nothing could be read, while there is nothing to draw.
  String get error => ready ? '' : _error;

  /// Reads the profile; throws when it cannot.
  @protected
  Future<void> read();

  Future<void> load() async {
    _error = '';
    notifyListeners();
    try {
      await read();
    } on GatewayException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = errorText(e);
    }
    notifyListeners();
  }

  /// Runs [change] unless another is running, and returns what it returned.
  /// What it throws is the caller's to tell.
  Future<T?> run<T>(Future<T> Function() change) async {
    if (_busy) return null;
    _busy = true;
    notifyListeners();
    try {
      return await change();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Reads something the page can do without: nothing is said when it fails.
  @protected
  Future<void> readAlso(Future<void> Function() more) async {
    try {
      await more();
    } catch (_) {
      // Its module is not on the page.
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
