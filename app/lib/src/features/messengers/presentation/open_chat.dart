import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_message.dart';
import '../../../shared/navigation/app_routes.dart';
import 'bridged_summary.dart';

/// Opens the chat [id] of the person, at the message [at]. One the list has
/// not brought yet is read by itself.
Future<void> openMessengerChat(BuildContext context, MessengerRepository repo, String id, {BridgedMessage? at}) async {
  if (id.isEmpty) return;
  final chat = await repo.find(id);
  if (!context.mounted) return;
  if (chat == null) {
    return context.showMessage(
      inlineText(
        context,
        'That chat is not here yet. Try again in a moment.',
        'این گفتگو هنوز نرسیده است. کمی بعد دوباره امتحان کنید.',
      ),
    );
  }
  if (at != null) repo.goTo(id, at);
  showMessengerChat(context, repo, chat);
}

/// The page of [chat].
void showMessengerChat(BuildContext context, MessengerRepository repo, BridgedChat chat) =>
    AppRoutes.current.openChat(context, summaryOfBridged(chat, imageUrl: repo.api.mediaUrl(chat.avatar) ?? ''));
