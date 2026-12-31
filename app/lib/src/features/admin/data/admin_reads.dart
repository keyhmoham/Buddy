import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../domain/models/llm_provider.dart';

/// What a settings page of the console reads: one call, by namespace and
/// action.
final adminReadProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, ({String namespace, String action})>(
  (ref, call) async => asJsonMap(await ref.watch(tootiServiceProvider).invokeAction(call.namespace, call.action)),
);

/// Who may sign in to this node and with which keys its computers speak.
final adminDirectoryProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  Future<Map<String, dynamic>> read(String action) =>
      ref.watch(adminReadProvider((namespace: 'enterprise', action: action)).future);
  final (settings, organizations, people) = await (
    read('settings_get'),
    read('organizations_list'),
    read('directory_list'),
  ).wait;
  return {...settings, 'organizations': organizations['organizations'], 'people': people['people']};
});

/// What people asked their assistant, by words of the question or answer.
final adminAILogProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, words) async => asJsonMaps(
    (await ref.watch(tootiServiceProvider).adminAILog(body: {if (words.isNotEmpty) 'q': words, 'limit': 50}))['rows'],
  ),
);

/// The emails the node may send.
final emailTemplatesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async => asJsonMaps((await ref.watch(tootiServiceProvider).emailTemplates())['templates']),
);

/// The node's model providers, and the kinds one can be.
final llmProvidersProvider = FutureProvider.autoDispose<({List<LlmProvider> providers, List<LlmKind> kinds})>((
  ref,
) async {
  final service = ref.watch(tootiServiceProvider);
  final (providers, kinds) = await (service.adminLlmProviders(), service.adminLlmKinds()).wait;
  return (providers: providers, kinds: kinds);
});

/// One project of the node, its work of late, and its files.
final adminProjectProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, space) async => asJsonMap(
    await ref.watch(tootiServiceProvider).invokeAction('spaces', 'space_detail', body: {'space': space, 'admin': true}),
  ),
);

/// One organization of the developer API: its balance, keys and people.
final adminOrgProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, org) async =>
      asJsonMap(await ref.watch(tootiServiceProvider).invokeAction('developer', 'admin_org', body: {'org': org})),
);

final adminWorkProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, space) async => asJsonMap(
    await ref
        .watch(tootiServiceProvider)
        .invokeAction('spaces', 'admin_work_log', body: {'space': space, 'limit': 200}),
  ),
);

final adminFilesProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
  (ref, space) async => asJsonMaps(
    asJsonMap(
      await ref.watch(tootiServiceProvider).invokeAction('spaces', 'admin_files', body: {'space': space}),
    )['files'],
  ),
);

/// One account of the node; null when there is none with this id.
final adminAccountProvider = FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, id) async {
  final read = await ref.watch(adminReadProvider((namespace: 'users', action: 'accounts_list')).future);
  return asJsonMaps(read['accounts']).where((a) => '${a['id']}' == id).firstOrNull;
});

/// What a person bought, was given and spent.
final adminFinanceProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, account) async => asJsonMap(
    await ref
        .watch(tootiServiceProvider)
        .invokeAction('finance', 'admin_account', body: {'account': account, 'limit': 200}),
  ),
);
