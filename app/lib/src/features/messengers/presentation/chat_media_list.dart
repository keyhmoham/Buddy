import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/network/cached_image.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../design/widgets/near_end.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_message.dart';
import '../data/network_reads.dart';
import 'chat/media_view.dart';

/// One drawer tab's worth of what a chat has shared: the node's kinds that belong to the tab (for example audio then voice),
/// read page by page in that order. Nothing is stored: the node reads the chat's history from its network each time.
class ChatMediaList extends ConsumerWidget {
  const ChatMediaList({super.key, required this.api, required this.chat, required this.kinds});
  final MessengerApi api;
  final BridgedChat chat;

  /// The node's kinds shown here: media, gif, audio, voice, files, docs, links. Their order is the order they are listed.
  final List<String> kinds;

  bool get _grid => kinds.every((k) => k == 'media' || k == 'gif');

  BridgedMessage _asMessage(LibraryItem it) => BridgedMessage(
    id: it.messageId,
    chatId: chat.id,
    sender: it.sender,
    kind: _messageKind(it.media),
    body: '',
    ts: it.ts,
    media: it.media,
  );

  Widget _errorView(BuildContext context, Object error, VoidCallback again) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md)),
              child: Text(error is GatewayException ? error.message : '$error', maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ),
          TextButton(onPressed: again, child: Text(inlineText(context, 'Could not load. Try again', 'بارگیری نشد. دوباره'))),
        ],
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = chatMediaProvider((api: api, chat: chat.id, kinds: kinds.join(' ')));
    final read = ref.watch(provider);
    final list = read.value;
    if (list == null) {
      return Center(
        child: read.isLoading
            ? const CircularProgressIndicator(strokeWidth: 2)
            : _errorView(context, read.error!, () => ref.invalidate(provider)),
      );
    }
    final items = list.items;
    void more() => unawaited(ref.read(provider.notifier).more());
    if (items.isEmpty) {
      return Center(child: Text(inlineText(context, 'Nothing here yet', 'هنوز چیزی نیست')));
    }
    // The next chunk is asked for by itself; the button is only for a chunk that failed.
    final footer = list.hasMore
        ? Padding(
            padding: context.insets(const EdgeInsets.all(AppSpacing.sm)),
            child: Center(child: list.moreError == null ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : _errorView(context, list.moreError!, more)),
          )
        : const SizedBox.shrink();
    final Widget body;
    if (_grid) {
      body = CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 128, mainAxisSpacing: 6, crossAxisSpacing: 6),
              itemCount: items.length,
              itemBuilder: (c, i) => CornerClip(corners: context.corners(AppShape.control), child: LibraryTile(item: items[i], api: api, chat: chat)),
            ),
          ),
          SliverToBoxAdapter(child: footer),
        ],
      );
    } else {
      body = ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: items.length + 1,
        itemBuilder: (c, i) {
          if (i == items.length) return footer;
          final it = items[i];
          if (it.kind == 'links' || it.url.isNotEmpty && it.media == null) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(AppIcons.link),
              title: Text(it.url, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: it.text.isEmpty ? null : Text(it.text, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () async {
                final u = Uri.tryParse(it.url);
                if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
              },
            );
          }
          return Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xs)),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MessageMediaView(message: _asMessage(it), api: api, foreground: Theme.of(c).colorScheme.onSurface),
            ),
          );
        },
      );
    }
    // The next chunk is asked for by itself while the list is shorter than the
    // screen or the person is near its end.
    return NearEnd(
      fill: true,
      within: 600,
      onNear: () {
        if (list.moreError == null) more();
      },
      child: body,
    );
  }
}

String _messageKind(BridgedMedia? media) {
  final m = media?.mime ?? '';
  if (m.startsWith('image/')) return 'image';
  if (m.startsWith('video/')) return 'video';
  if (m.startsWith('audio/')) return 'audio';
  return 'file';
}

/// One square of the media grid: a picture, or a marked tile for a video or GIF (clips are not all started at once).
/// A tap goes straight to the full-screen viewer.
class LibraryTile extends StatelessWidget {
  const LibraryTile({
    super.key,
    required this.item,
    required this.api,
    required this.chat,
  });
  final LibraryItem item;
  final MessengerApi api;
  final BridgedChat chat;

  Future<void> _open(BuildContext context) async {
    final m = item.media;
    if (m == null) return;
    final String url;
    try {
      url = await api.mediaUrl(m.url, chat: chat.id);
    } catch (_) {
      return;
    }
    if (!context.mounted) return;
    if (_messageKind(m) == 'video') {
      showVideoViewer(context, url);
    } else {
      showImageViewer(context, url, title: m.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = item.media;
    final scheme = Theme.of(context).colorScheme;
    final video = (m?.mime ?? '').startsWith('video/');
    return InkWell(
      onTap: () => unawaited(_open(context)),
      child: ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: video || m == null
            ? Center(
                child: Icon(
                  AppIcons.circlePlay,
                  size: context.iconSize(34),
                  color: scheme.onSurfaceVariant,
                ),
              )
            : FutureBuilder<String>(
                future: api.mediaUrl(m.url, chat: chat.id),
                builder: (c, s) => s.hasData
                    ? Image(
                        image: cachedNetworkImage(s.data!, cacheWidth: 240),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          AppIcons.imageOff,
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
      ),
    );
  }
}
