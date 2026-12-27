import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/llm_provider.dart';

/// The model providers an agent can think with, each with its models.
final llmCatalogProvider = FutureProvider.autoDispose<List<LlmProvider>>((ref) async {
  final providers = await ref.watch(buddyServiceProvider).fetchLlmCatalog();
  return [
    for (final p in providers)
      if (p.models.isNotEmpty) p,
  ];
});
