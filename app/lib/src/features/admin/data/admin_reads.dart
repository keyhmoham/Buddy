import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../domain/models/llm_provider.dart';

/// What a settings page of the console reads: one call, by namespace and
/// action.
final adminReadProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String namespace, String action})>(
      (ref, call) async => asJsonMap(await ref.watch(buddyServiceProvider).invokeAction(call.namespace, call.action)),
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
    (await ref.watch(buddyServiceProvider).adminAILog(body: {
      if (words.isNotEmpty) 'q': words,
      'limit': 50,
    }))['rows'],
  ),
);

/// The emails the node may send.
final emailTemplatesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async => asJsonMaps((await ref.watch(buddyServiceProvider).emailTemplates())['templates']),
);

/// The node's model providers, and the kinds one can be.
final llmProvidersProvider = FutureProvider.autoDispose<({List<LlmProvider> providers, List<LlmKind> kinds})>((ref) async {
  final service = ref.watch(buddyServiceProvider);
  final (providers, kinds) = await (service.adminLlmProviders(), service.adminLlmKinds()).wait;
  return (providers: providers, kinds: kinds);
});
