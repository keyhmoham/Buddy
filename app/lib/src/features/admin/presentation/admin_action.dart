import 'package:flutter/material.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../domain/admin_call.dart';
import 'admin_forms.dart';

/// What the node answered to a form, and what to say about it.
typedef AdminDone = ({dynamic answer, String said});

/// Asks what [call] needs and makes it; null when the person thought better of
/// it. What goes wrong is thrown.
Future<AdminDone?> runAdminForm(BuildContext context, AdminCall call) async {
  final body = await showAdminActionForm(
    context,
    namespace: call.namespace,
    action: call.action,
    initialBody: call.body,
  );
  if (body == null || !context.mounted) return null;
  final service = context.read(tootiServiceProvider);
  Future<dynamic> run() =>
      service.invokeAction(call.namespace, call.action, body: body, timeout: const Duration(minutes: 10));
  if (call.namespace == 'bots' && call.action == 'agent_import_samples') {
    return _importAll(run, wanted: () => context.mounted);
  }
  return (answer: await run(), said: adminActionDone(call.namespace, call.action));
}

/// One call imports for a bounded time; carries on until nothing is left.
Future<AdminDone> _importAll(Future<dynamic> Function() run, {required bool Function() wanted}) async {
  int count(Object? value, String key) => asJsonNum(asJsonMap(value)[key]).toInt();
  var answer = await run();
  var added = count(answer, 'added'), failed = count(answer, 'failed'), left = count(answer, 'remaining');
  var reason = _importFailure(answer);
  for (var round = 0; round < 40 && left > 0 && wanted(); round++) {
    final before = added;
    answer = await run();
    added += count(answer, 'added');
    failed += count(answer, 'failed');
    reason ??= _importFailure(answer);
    left = count(answer, 'remaining');
    if (added == before) break;
  }
  return (
    answer: answer,
    said:
        'Added $added agent${added == 1 ? '' : 's'}'
        '${failed > 0 ? ', $failed failed${reason == null ? '' : ' ($reason)'}' : ''}'
        '${left > 0 ? ', $left left (run import again)' : ''}',
  );
}

/// Why the first agent of an import was not added, null when all were.
String? _importFailure(dynamic value) {
  for (final row in asJsonMaps(asJsonMap(value)['results'])) {
    final error = '${row['error'] ?? ''}'.trim();
    if (row['status'] == 'failed' && error.isNotEmpty) return error;
  }
  return null;
}
