import 'package:flutter/foundation.dart';

import '../../../data/repositories/my_bots.dart';
import '../../../data/services/buddy_service.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/tool_models.dart';
import '../../tools/data/tools_api.dart';
import 'agent_create_form.dart';

/// What a person does with the bots they made.
class BotWork {
  BotWork(this._service, this._bots);
  final BuddyService _service;
  final MyBots _bots;

  ToolsApi get _tools => ToolsApi.of(_service);

  /// One form for the backend of an app (external, managed or installed) and
  /// its frontend (none or static).
  Future<void> createTool(ToolDraft draft) async {
    await _tools.create(draft);
    await _bots.refresh();
  }

  Future<void> createAgent(BotFormResult form) async {
    final created = await _service.createBot(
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
        await _service.setBotAvatar(created.id, form.avatar);
      } catch (_) {
        // The agent exists; it shows its initials until a creature is set.
      }
    }
    await _bots.refresh();
  }

  /// How [bot] is configured today, as its form.
  Future<BotFormResult> formOf(Bot bot) async => BotFormResult.fromDetail(
    await _service.fetchBotDetail(bot.id),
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
    await _service.editBot(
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
    if (repictured) await _service.setBotAvatar(bot.id, after.avatar);
    await _bots.refresh();
    return true;
  }

  Future<ToolInfo> toolOf(Bot bot) => _tools.get(bot.id);

  Future<ToolInfo> saveTool(Bot bot, ToolEdit changes) async {
    final saved = await _tools.edit(bot.id, changes);
    await _bots.refresh();
    return saved;
  }

  Future<String> descriptionOf(Bot bot) async =>
      '${(await _service.fetchBotDetail(bot.id))['description'] ?? ''}';

  /// Null leaves a value as it is.
  Future<void> saveProfile(Bot bot, {String? name, String? description}) async {
    await _service.editBot(bot.id, name: name, description: description);
    await _bots.refresh();
  }

  Future<void> setAvatar(Bot bot, String fileId) async {
    await _service.setBotAvatar(bot.id, fileId);
    _bots.put(bot.withAvatar(fileId));
  }

  /// [op] is 'start' or 'stop'.
  Future<void> run(Bot bot, String op) async {
    await _service.botLifecycle(bot.id, op);
    await _bots.refresh();
  }

  /// An app runs in a space: this adds it to [space] unless it is there.
  Future<void> bringTo(String space, Bot bot) async {
    final there = await _service.fetchSpaceBots(space);
    if (!there.any((b) => b.id == bot.id)) {
      await _service.addBotToSpace(space, bot.id);
    }
  }
}
