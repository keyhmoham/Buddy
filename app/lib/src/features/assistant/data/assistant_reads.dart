import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';

extension _Asks on Ref {
  Future<Map<String, dynamic>> ask(String namespace, String action, [Map<String, dynamic> body = const {}]) async =>
      asJsonMap(await watch(buddyServiceProvider).invokeAction(namespace, action, body: body));
}

/// What the person's assistant depends on, each checked by the node now.
final setupCheckProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.ask('proactive', 'setup_check'),
);

/// Where the assistant is reached and what it does on its own. A node without
/// one of the two still answers the other ({'missing': true}).
final connectionsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  Future<Map<String, dynamic>> safe(String namespace, String action) =>
      ref.ask(namespace, action).catchError((_) => <String, dynamic>{'missing': true});
  final (channels, proactive) = await (
    safe('channels', 'status'),
    safe('proactive', 'settings_get'),
  ).wait;
  return {'channels': channels, 'proactive': proactive};
});

/// The folders shared with the person's agents, the names of the projects they
/// can come from ('projects'), and the person's own computers where the node
/// allows those ('hosts').
final sharedFoldersProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final spaces = ref.watch(mySpacesProvider.future);
  final status = await ref.ask('hostaccess', 'status');
  final hosts = status['host_enabled'] == true ? (await ref.ask('hostaccess', 'hosts'))['hosts'] : null;
  return {
    ...status,
    'hosts': hosts ?? const <dynamic>[],
    'projects': {for (final s in await spaces) s.id: s.name},
  };
});

/// The folders inside folder `path` of a project's computer, by name.
final projectFoldersProvider = FutureProvider.autoDispose
    .family<List<String>, ({String space, String path})>((ref, at) async {
      final out = await ref.ask('spaces', 'sandbox_files', {
        'space': at.space,
        'operation': 'list',
        'path': at.path,
      });
      if (out['ok'] == false) throw Exception('${out['error'] ?? ''}');
      return [
        for (final i in asJsonMaps(out['items']))
          if (i['type'] == 'dir') '${i['name']}',
      ]..sort();
    });

/// What the assistant offers to do next; empty when it has nothing, and on a
/// node without such offers.
final suggestionProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  ref.follow(const {'today'});
  final latest = await ref
      .watch(buddyServiceProvider)
      .invokeAction('proactive', 'suggestion_latest')
      .catchError((_) => null);
  return asJsonMap(asJsonMap(latest)['task']);
});
