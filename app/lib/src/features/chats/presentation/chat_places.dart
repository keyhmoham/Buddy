import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/brand.dart';
import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/chats.dart';
import '../../../data/repositories/messengers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../domain/models/chat_summary.dart';
import '../../messengers/presentation/bridged_chat_view.dart';
import '../../messengers/presentation/bridged_summary.dart';
import 'chat_page.dart';

/// The direct chat with an account, which may have no row in the list yet.
final _directChatProvider = FutureProvider.autoDispose.family<ChatSummary, String>((ref, peer) {
  ref.watch(accountIdProvider);
  return ref.read(chatsProvider.notifier).openDirect(peer);
});

/// A chat of a connected messenger by its id; null when the person has none.
final _messengerChatProvider = FutureProvider.autoDispose.family<ChatSummary?, String>((ref, id) async {
  ref.watch(accountIdProvider);
  final chat = await ref.watch(messengersProvider)?.find(id);
  return chat == null ? null : summaryOfBridged(chat);
});

/// The direct chat with the account [peer], at its address. [known] is its
/// row, when it was opened from one.
class DirectChatPlace extends ConsumerStatefulWidget {
  const DirectChatPlace({super.key, required this.peer, this.known, this.beside = false});

  final String peer;
  final ChatSummary? known;

  /// It fills the pane beside a list: there is no way back from it.
  final bool beside;

  @override
  ConsumerState<DirectChatPlace> createState() => _DirectChatPlaceState();
}

class _DirectChatPlaceState extends ConsumerState<DirectChatPlace> {
  /// The chat as it was when the page opened: what changes in it, the page
  /// follows by itself.
  late ChatSummary? _chat =
      widget.known ?? ref.read(chatsProvider).direct.where((c) => c.peer?.id == widget.peer).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final provider = _directChatProvider(widget.peer);
    final chat = _chat ??= ref.watch(provider).value;
    if (chat != null) {
      return PlaceAccent(
        ColorProps.chat,
        child: ChatPage(chat: chat, embedded: widget.beside),
      );
    }
    return _ChatWait(error: ref.watch(provider).error, beside: widget.beside, onRetry: () => ref.invalidate(provider));
  }
}

/// The chat [id] of a connected messenger, at its address.
class MessengerChatPlace extends ConsumerStatefulWidget {
  const MessengerChatPlace({super.key, required this.id, this.known, this.beside = false});

  final String id;
  final ChatSummary? known;
  final bool beside;

  @override
  ConsumerState<MessengerChatPlace> createState() => _MessengerChatPlaceState();
}

class _MessengerChatPlaceState extends ConsumerState<MessengerChatPlace> {
  late ChatSummary? _chat = widget.known;

  @override
  Widget build(BuildContext context) {
    final provider = _messengerChatProvider(widget.id);
    final chat = _chat ??= ref.watch(provider).value;
    if (chat != null) {
      return PlaceAccent(
        ColorProps.chat,
        child: BridgedChatView(chat: chat, embedded: widget.beside),
      );
    }
    final read = ref.watch(provider);
    return _ChatWait(
      error:
          read.error ??
          (read.isLoading
              ? null
              : inlineText(context, 'This chat is not among yours.', 'این گفتگو در میان گفتگوهای شما نیست.')),
      beside: widget.beside,
      onRetry: () => ref.invalidate(provider),
    );
  }
}

/// The person's chat with their assistant.
class AssistantPlace extends ConsumerWidget {
  const AssistantPlace({super.key, this.draft = '', this.onBack, this.bottomInset = 0});

  /// What its field starts with; the person still has to send it.
  final String draft;

  /// Leaves it, where it is a page of its own.
  final VoidCallback? onBack;

  /// Room for what the system draws over its end.
  final double bottomInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(assistantChatProvider);
    final chat = read.value;
    if (chat == null) {
      return _ChatWait(
        error: switch (read.error) {
          final error? when !read.isLoading => context.l10n.couldNotOpenDecillionAssistant3(
            errorText(error),
            Brand.shown,
          ),
          _ => null,
        },
        beside: onBack == null,
        onRetry: () => ref.invalidate(assistantChatProvider),
      );
    }
    return PlaceAccent(
      ColorProps.chat,
      child: ChatPage(
        // Other words to start with are another start.
        key: ValueKey(draft),
        chat: chat,
        embedded: true,
        bottomInset: bottomInset,
        onBack: onBack,
        initialDraft: draft,
      ),
    );
  }
}

/// Stands where a chat will be: it is on its way, or [error] says why not.
class _ChatWait extends StatelessWidget {
  const _ChatWait({required this.error, required this.beside, required this.onRetry});

  final Object? error;
  final bool beside;
  final VoidCallback onRetry;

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
              SizedBox(height: context.space(12)),
              FilledButton(onPressed: onRetry, child: Text(context.l10n.retry)),
            ],
          ),
        ),
      },
    ),
  );
}

/// What a wide window shows beside the list before a chat is chosen.
class ChatPlaceholder extends StatelessWidget {
  const ChatPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.messagesSquare, size: context.iconSize(36), color: scheme.onSurfaceVariant),
          SizedBox(height: context.space(12)),
          Text(context.l10n.selectAChat, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
