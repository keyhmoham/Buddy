import 'package:flutter/foundation.dart';

import '../../../domain/models/bot.dart';
import '../../../domain/models/tool_models.dart';
import '../../tools/data/tools_api.dart';
import 'agent_create_form.dart';
import '../../../data/services/buddy_service.dart';

/// The bots a person made, and what can be done with them.
class AgentsModel extends ChangeNotifier {
  AgentsModel(this.service, {this.onChanged});
  final BuddyService service;

  /// The bots are not what they were.
  final VoidCallback? onChanged;

  List<Bot> bots = const [];
  bool loading = true;
  String? error;
  bool _gone = false;

  ToolsApi get _tools => ToolsApi.of(service);

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    _tell();
    try {
      bots = await service.fetchBots();
      if (!_gone) onChanged?.call();
    } catch (e) {
      error = '$e';
    }
    loading = false;
    _tell();
  }

  /// One form for the backend of an app (external, managed or installed) and
  /// its frontend (none or static).
  Future<void> createTool(ToolDraft draft) async {
    await _tools.create(draft);
    await load();
  }

  Future<void> createAgent(BotFormResult form) async {
    final created = await service.createBot(
      name: form.name,
      kind: form.kind,
      vmType: form.vmType,
      description: form.description,
      instructions: form.instructions,
      provider: form.provider,
      model: form.model,
      maxTurns: form.maxTurns,
      maxTokens: form.maxTokens,
      skills: form.skills,
      module: form.module,
      frontend: form.frontend.isEmpty ? null : form.frontend,
      widgetDsl: form.widgetDsl,
      cpu: form.cpu,
      memoryMb: form.memoryMb,
      diskMb: form.diskMb,
    );
    if (form.avatar.isNotEmpty && created.id.isNotEmpty) {
      // Its creature, kept in the avatar field as the Expo client does.
      try {
        await service.setBotAvatar(created.id, form.avatar);
      } catch (_) {
        // The agent exists; it shows its initials until a creature is set.
      }
    }
    await load();
  }

  /// How [bot] is configured today, as its form.
  Future<BotFormResult> formOf(Bot bot) async => BotFormResult.fromDetail(
    await service.fetchBotDetail(bot.id),
  ).withAvatar(bot.avatar);

  /// Saves what differs between the two forms; false when nothing does.
  Future<bool> saveAgent(
    Bot bot,
    BotFormResult before,
    BotFormResult after,
  ) async {
    T? changed<T>(T now, T was) => now == was ? null : now;
    final resized =
        after.cpu != before.cpu ||
        after.memoryMb != before.memoryMb ||
        after.diskMb != before.diskMb;
    final backbone =
        after.provider != before.provider || after.model != before.model;
    final reskilled = !listEquals(
      [for (final s in after.skills) s['name']],
      [for (final s in before.skills) s['name']],
    );
    final repictured = after.avatar != before.avatar;
    if (after.name == before.name &&
        after.description == before.description &&
        after.instructions == before.instructions &&
        after.maxTurns == before.maxTurns &&
        after.maxTokens == before.maxTokens &&
        !backbone &&
        !reskilled &&
        !resized &&
        !repictured) {
      return false;
    }
    await service.editBot(
      bot.id,
      name: changed(after.name, before.name),
      description: changed(after.description, before.description),
      instructions: changed(after.instructions, before.instructions),
      provider: backbone ? after.provider : null,
      model: backbone ? after.model : null,
      maxTurns: changed(after.maxTurns, before.maxTurns),
      maxTokens: changed(after.maxTokens, before.maxTokens),
      skills: reskilled ? after.skills : null,
      cpu: resized ? after.cpu : null,
      memoryMb: resized ? after.memoryMb : null,
      diskMb: resized ? after.diskMb : null,
    );
    if (repictured) await service.setBotAvatar(bot.id, after.avatar);
    await load();
    return true;
  }

  Future<ToolInfo> toolOf(Bot bot) => _tools.get(bot.id);

  Future<ToolInfo> saveTool(Bot bot, ToolEdit changes) async {
    final saved = await _tools.edit(bot.id, changes);
    await load();
    return saved;
  }

  Future<String> descriptionOf(Bot bot) async =>
      '${(await service.fetchBotDetail(bot.id))['description'] ?? ''}';

  /// Null leaves a value as it is.
  Future<void> saveProfile(Bot bot, {String? name, String? description}) async {
    await service.editBot(bot.id, name: name, description: description);
    await load();
  }

  Future<void> setAvatar(Bot bot, String fileId) async {
    await service.setBotAvatar(bot.id, fileId);
    bots = [for (final b in bots) b.id == bot.id ? b.withAvatar(fileId) : b];
    _tell();
  }

  /// [op] is 'start' or 'stop'.
  Future<void> run(Bot bot, String op) async {
    await service.botLifecycle(bot.id, op);
    await load();
  }

  /// An app runs in a space: this adds it to [space] unless it is there.
  Future<void> bringTo(String space, Bot bot) async {
    final there = await service.fetchSpaceBots(space);
    if (!there.any((b) => b.id == bot.id)) {
      await service.addBotToSpace(space, bot.id);
    }
  }
}
