import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/repositories/messengers.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../domain/models/messenger.dart';

/// Something about the chat [id] of a connected messenger, on a page of its
/// own over the chat. It waits until the chat is read.
class ChatPanel extends ConsumerWidget {
  const ChatPanel({super.key, required this.id, required this.builder});

  final String id;
  final Widget Function(MessengerRepository repo, MessengerApi api, BridgedChat chat) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(messengersProvider), api = ref.watch(messengerApiProvider);
    if (repo == null || api == null) {
      return ChatWait(error: context.l10n.messengersAreNotAvailableOnThis);
    }
    final read = repo.chat(id) == null ? ref.watch(messengerChatProvider(id)) : null;
    // A chat that was left meanwhile keeps its page until that closes.
    final chat = repo.chat(id) ?? read?.value;
    if (chat != null) return builder(repo, api, chat);
    return ChatWait(
      error: read!.error ?? (read.isLoading ? null : notYourChat(context)),
      onRetry: () => ref.invalidate(messengerChatProvider(id)),
    );
  }
}

String notYourChat(BuildContext context) =>
    inlineText(context, 'This chat is not among yours.', 'این گفتگو در میان گفتگوهای شما نیست.');

/// Stands where a chat, or a page about it, will be: it is on its way, or
/// [error] says why not.
class ChatWait extends StatelessWidget {
  const ChatWait({super.key, required this.error, this.beside = false, this.onRetry});

  final Object? error;

  /// It fills the pane beside a list: there is no way back from it.
  final bool beside;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.surfaceColor(SurfaceRole.page),
    appBar: beside ? null : PageAppBar(title: const SizedBox.shrink()),
    body: Center(
      child: switch (error) {
        null => const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2)),
        final error => Padding(
          padding: context.insets(const EdgeInsets.all(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(errorText(error), textAlign: TextAlign.center),
              if (onRetry != null) ...[
                SizedBox(height: context.space(12)),
                FilledButton(onPressed: onRetry, child: Text(context.l10n.retry)),
              ],
            ],
          ),
        ),
      },
    ),
  );
}
