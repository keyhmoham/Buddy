import 'dart:async';
import '../../../domain/models/llm_provider.dart';
import 'buddy_api.dart';

/// The node: its models, plugins and developers.
mixin AdminApi on BuddyApi {
  /// One action of the developer console (`developer.<action>`), signed in
  /// as the person; [body] usually names the organization ("org").
  Future<Map<String, dynamic>> developer(String action,
      [Map<String, dynamic> body = const {}]) async {
    final resp = await client.call('developer', action,
        body: body, requestTimeout: const Duration(minutes: 3));
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> adminTelemetry() async {
    final resp = await client.call('admin', 'telemetry');
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> adminPlugins() async {
    final resp = await client.call('admin', 'plugins_list');
    final list = (resp.body as Map?)?['plugins'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> adminActions() async {
    final resp = await client.call('admin', 'actions_list');
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// LLM providers configured by the node admin (keys masked). Admin only.
  Future<List<LlmProvider>> adminLlmProviders() async {
    final resp = await client.call('llm', 'llm_providers_list');
    final list = (resp.body as Map?)?['providers'] as List? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(LlmProvider.fromJson)
        .toList();
  }

  /// Supported provider kinds with their default endpoints. Admin only.
  Future<List<LlmKind>> adminLlmKinds() async {
    final resp = await client.call('llm', 'llm_kinds');
    final list = (resp.body as Map?)?['kinds'] as List? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(LlmKind.fromJson)
        .toList();
  }

  /// Create or update an LLM provider. An empty [apiKey] on update keeps the
  /// stored key.
  Future<LlmProvider> adminSetLlmProvider({
    String? id,
    required String name,
    required String kind,
    String baseUrl = '',
    String apiKey = '',
    bool enabled = true,
    bool isDefault = false,
    required List<LlmModel> models,
    String imageModel = '',
    double imagePrice = 0,
  }) async {
    final resp = await client.call('llm', 'llm_provider_set', body: {
      if (id != null && id.isNotEmpty) 'id': id,
      'name': name,
      'kind': kind,
      if (baseUrl.isNotEmpty) 'base_url': baseUrl,
      if (apiKey.isNotEmpty) 'api_key': apiKey,
      'enabled': enabled,
      'is_default': isDefault,
      'models': [for (final m in models) m.toJson()],
      'image_model': imageModel,
      'image_price': imagePrice,
    });
    final m = (resp.body as Map?)?['provider'];
    return LlmProvider.fromJson((m as Map).cast<String, dynamic>());
  }

  Future<void> adminDeleteLlmProvider(String id) async {
    await client.call('llm', 'llm_provider_delete', body: {'id': id});
  }

  /// The LLM providers + models agents can use as their backbone, with token
  /// prices (credits per 1M tokens). Available to every user.
  Future<List<LlmProvider>> fetchLlmCatalog() async {
    final resp = await client.call('llm', 'llm_models');
    final list = (resp.body as Map?)?['providers'] as List? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(LlmProvider.fromJson)
        .toList();
  }
}
