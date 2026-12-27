import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';

/// What each page of the developer console reads, by organization
/// ('personal' is the person's own).
typedef DeveloperRead = FutureProvider<Json>;
typedef Json = Map<String, dynamic>;

extension _Developer on Ref {
  Future<Json> call(String action, [Json body = const {}]) =>
      watch(buddyServiceProvider).developer(action, body);
}

/// Something a page asks for that the person can change: a period, a filter,
/// the platform shown. What is on screen stays until the new answer is there.
class Picked<T> extends Notifier<T> {
  Picked(this.first);
  final T first;

  @override
  T build() => first;

  void pick(T value) => state = value;
}

final developerOrgsProvider = FutureProvider.autoDispose<Json>(
  (ref) => ref.call('orgs_list'),
);

final developerOverviewProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) async {
  final results = await Future.wait([
    ref.call('wallet_get', {'org': org}),
    ref.call('settings_get', {'org': org}),
    ref.call('usage_report', {'org': org, 'days': 30}),
  ]);
  return {'wallet': results[0], 'settings': results[1], 'usage': results[2]};
});

final developerUsageDaysProvider = NotifierProvider.autoDispose<Picked<int>, int>(() => Picked(30));

final developerUsageProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, org) => ref.call('usage_report', {
    'org': org,
    'days': ref.watch(developerUsageDaysProvider),
    'tz': DateTime.now().timeZoneOffset.inMinutes,
  }),
);

/// Which requests the log shows: '' or an outcome, and words to look for.
typedef LogsAsk = ({String status, String query});

final developerLogsAskProvider = NotifierProvider.autoDispose<Picked<LogsAsk>, LogsAsk>(
  () => Picked((status: '', query: '')),
);

final developerLogsProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) {
  final ask = ref.watch(developerLogsAskProvider);
  return ref.call('logs_list', {
    'org': org,
    'limit': 100,
    'filter': {'status': ask.status, 'query': ask.query},
  });
});

final developerStorageProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) async {
  final results = await Future.wait([
    ref.call('storage_info', {'org': org}),
    ref.call('files_list', {'org': org}),
  ]);
  return {'info': results[0], 'files': results[1]['files']};
});

final developerTeamProvider = FutureProvider.autoDispose.family<Json, String>(
  (ref, org) async => org == 'personal' ? const {} : await ref.call('members_list', {'org': org}),
);

final developerModelsProvider = FutureProvider.autoDispose<Json>((ref) => ref.call('models'));

final developerKeysProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) async {
  final keys = await ref.call('keys_list', {'org': org});
  var platforms = <Json>[];
  try {
    platforms = asJsonMaps((await ref.call('platforms_list', {'org': org}))['platforms']);
  } catch (_) {
    // An older node, or a role that cannot see platforms: keys still show.
  }
  return {...keys, 'platforms': platforms};
});

final developerComputersProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) async {
  final results = await Future.wait([
    ref.call('computers_list', {'org': org}),
    ref.call('computers_options', {'org': org}),
  ]);
  return {'list': results[0]['computers'], 'options': results[1]};
});

/// The list follows the runs.
final developerWorkflowsProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) {
  ref.follow(const {'workflow'}, unheard: const Duration(seconds: 5));
  return ref.call('workflow_runs', {'org': org, 'limit': 30});
});

/// The id of the platform shown ('': the first).
final developerPlatformProvider = NotifierProvider.autoDispose<Picked<String>, String>(() => Picked(''));

final developerPlatformsProvider = FutureProvider.autoDispose.family<Json, String>((ref, org) async {
  final picked = ref.watch(developerPlatformProvider);
  final platforms = asJsonMaps((await ref.call('platforms_list', {'org': org}))['platforms']);
  if (platforms.isEmpty) return {'platforms': platforms};
  final platform = platforms.firstWhere((p) => p['id'] == picked, orElse: () => platforms.first);
  final Json which = {'org': org, 'platform': '${platform['id']}'};
  final stats = await ref.call('platform_stats', which);
  final users = await ref.call('platform_users', {...which, 'limit': 50});
  final frontend = asJsonMap(platform['frontend']);
  Json build = const {};
  if (frontend.isNotEmpty && frontend['ui'] != 'web') {
    try {
      build = asJsonMap((await ref.call('platform_client_status', which))['build']);
    } catch (_) {
      // An older node: no platform apps.
    }
  }
  return {
    'platform': platform,
    ...stats,
    'platforms': platforms,
    'users': users['users'],
    'clientBuild': build,
  };
});

/// Every action the node offers. The node has no list of them for
/// developers; the administrator's is read.
final developerActionsProvider = FutureProvider.autoDispose<Json>((ref) async {
  final read = asJsonMap(await ref.watch(buddyServiceProvider).invokeAction('admin', 'actions_list'));
  return {
    'namespaces': [
      for (final n in asJsonMaps(read['namespaces']))
        if ('${n['namespace'] ?? n['name'] ?? ''}' case final name)
          {
            'name': name,
            'actions': [
              for (final a in asJsonMaps(n['actions']))
                {
                  'name': '${a['name'] ?? ''}',
                  'summary': '${a['summary'] ?? ''}',
                  'path': '/v1/$name/${a['name'] ?? ''}',
                },
            ],
          },
    ],
  };
});
