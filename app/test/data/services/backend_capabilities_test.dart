import 'dart:io';

import 'package:buddy/src/data/services/backend_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// The admin console sends its calls through BuddyService.invokeAction,
/// which refuses any action missing from the client contract before it
/// reaches the node. Every action the console names must be listed.
void main() {
  test('every admin console action is in the client contract', () {
    final dir = Directory('lib/src/features/admin');
    final call = RegExp(r"""(?:_Call|AdminCall)\(\s*'(\w+)',\s*'(\w+)'""");
    final invoke = RegExp(r"""invokeAction\(\s*'(\w+)',\s*'(\w+)'""");
    final calls = <String>{};
    for (final file in dir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final m in [
        ...call.allMatches(source),
        ...invoke.allMatches(source)
      ]) {
        calls.add('${m[1]}.${m[2]}');
      }
    }
    expect(calls, contains('users.admin_chat_reports'));
    expect(calls, isNot(contains('spaces.admins_space_get')));
    expect(calls, isNot(contains('spaces.admin_chat_reports')));
    final missing = calls.where((c) {
      final [namespace, action] = c.split('.');
      return !BackendCapabilities.contains(namespace, action);
    }).toList();
    expect(missing, isEmpty, reason: 'not in BackendCapabilities.actions');
  });

  test('every action the app sends through BuddyService.actionMap or invokeAction is in the contract', () {
    // A literal pair the contract does not list is refused on the device before it reaches the node, and most callers
    // swallow that: the feature just looks broken (a messenger chat without a room had no whiteboard to draw on).
    final call = RegExp(r"""(?:actionMap|invokeAction)\(\s*'(\w+)',\s*'(\w+)'""");
    final missing = <String>{};
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final m in call.allMatches(file.readAsStringSync())) {
        if (!BackendCapabilities.contains(m[1]!, m[2]!)) missing.add('${m[1]}.${m[2]} (${file.path})');
      }
    }
    expect(missing, isEmpty, reason: 'not in BackendCapabilities.actions');
  });
}
