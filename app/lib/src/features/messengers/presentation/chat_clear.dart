import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../domain/models/messenger.dart';

/// "Clear this chat" for a chat of a messenger: says what it will do on that network (the node knows: [BridgedChat.clearMode]),
/// asks, clears, and says what really happened, which can be less than promised (a network that refused falls back to hiding).
/// Returns the text to show the person afterwards, or null when they changed their mind.
Future<String?> clearBridgedChat(
  BuildContext context,
  MessengerRepository repo,
  BridgedChat chat,
  String platformName,
) async {
  final l = context.l10n;
  final message = switch (chat.clearMode) {
    'empties' => l.clearChatEmpties(platformName),
    'removes' => l.clearChatRemoves(platformName),
    _ => l.clearChatHides(platformName),
  };
  final ok = await confirmAppAction(
    context,
    icon: AppIcons.brushCleaning,
    title: l.clearChatHere,
    message: message,
    action: l.clearAction,
    destructive: true,
  );
  if (!ok || !context.mounted) return null;
  final r = await repo.clearChat(chat.id);
  if (!context.mounted) return null;
  return !r.onNetwork
      ? l.clearDoneHidden(platformName)
      : r.removed
      ? l.clearDoneRemoved(platformName)
      : l.clearDoneEmptied(platformName);
}
