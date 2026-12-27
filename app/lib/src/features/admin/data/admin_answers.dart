import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../domain/admin_call.dart';

/// What the node answered to the calls of a page of the console, by label.
@immutable
class AdminPageData {
  const AdminPageData([this.results = const {}, this.loading = true]);
  final Map<String, dynamic> results;

  /// Whether the first answers are still on their way.
  final bool loading;
}

/// The answers a page shows, by the calls it makes. They last until the admin
/// leaves the page.
final adminAnswersProvider = NotifierProvider.autoDispose.family<AdminAnswers, AdminPageData, List<AdminCall>>(
  AdminAnswers.new,
);

class AdminAnswers extends Notifier<AdminPageData> {
  AdminAnswers(this.calls);
  final List<AdminCall> calls;

  /// Request fields a page set for one of its calls (a finance period, say),
  /// by the call's label.
  final _asked = <String, Map<String, dynamic>>{};
  Future<void>? _reading;

  @override
  AdminPageData build() {
    Future.microtask(() async {
      await _read(keepOnError: false);
      if (ref.mounted) state = AdminPageData(state.results, false);
    });
    return const AdminPageData();
  }

  /// Reads the page again in place. Data already on screen stays visible and
  /// every answer updates only its own panel when it is there, so a live page
  /// never falls back to its loading state. Requests that overlap (ticks, pull
  /// to refresh, the refresh button) share one round trip; [afterChange] waits
  /// for one already in flight and reads again, so that the result of a change
  /// is never missed.
  Future<void> refresh({bool background = false, bool afterChange = false}) {
    if (state.loading) return Future.value();
    if (_reading case final pending?) {
      return afterChange ? pending.then((_) => refresh()) : pending;
    }
    return _reading = _read(keepOnError: background).whenComplete(() => _reading = null);
  }

  /// Asks one call again with [body] added to its request.
  Future<void> ask(String label, Map<String, dynamic> body) {
    _asked[label] = body;
    return refresh(afterChange: true);
  }

  /// Shows what a change answered in the panel of that call.
  void show(String label, dynamic value) => state = AdminPageData({...state.results, label: value}, state.loading);

  Future<void> _read({required bool keepOnError}) async {
    if (!ref.mounted) return;
    final service = ref.read(buddyServiceProvider);
    await Future.wait(
      calls.map((call) async {
        dynamic value;
        try {
          value = await service.invokeAction(
            call.namespace,
            call.action,
            body: {...call.body, ...?_asked[call.label]},
            timeout: const Duration(minutes: 3),
          );
        } catch (error) {
          value = {'error': '$error'};
          if (!ref.mounted) return;
          // A missed background tick keeps the last good data instead of
          // replacing a working panel with an error.
          final before = state.results[call.label];
          if (keepOnError && before != null && !_failed(before)) return;
        }
        if (!ref.mounted) return;
        // An answer that says the same leaves the panel untouched.
        if (state.results.containsKey(call.label) &&
            const DeepCollectionEquality().equals(state.results[call.label], value)) {
          return;
        }
        show(call.label, value);
      }),
    );
  }

  static bool _failed(dynamic value) => value is Map && value.containsKey('error');
}
