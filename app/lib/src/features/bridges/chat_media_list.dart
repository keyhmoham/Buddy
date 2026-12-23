import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/cached_image.dart';
import '../../core/network/messenger_api.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/messenger.dart';
import '../explore/explore_text.dart';
import 'chat/media_view.dart';

/// One drawer tab's worth of what a chat has shared: the node's kinds that belong to the tab (for example audio then voice),
/// read page by page in that order. Nothing is stored: the node reads the chat's history from its network each time.
class ChatMediaList extends StatefulWidget {
  const ChatMediaList({super.key, required this.api, required this.chat, required this.kinds});
  final MessengerApi api;
  final BridgedChat chat;

  /// The node's kinds shown here: media, gif, audio, voice, files, docs, links. Their order is the order they are listed.
  final List<String> kinds;

  @override
  State<ChatMediaList> createState() => _ChatMediaListState();
}

class _ChatMediaListState extends State<ChatMediaList> {
  final List<LibraryItem> _items = [];
  final Map<String, String> _next = {};
  final Set<String> _done = {};
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  /// The kind being read now: the first one whose history is not used up.
  String? get _current {
    for (final k in widget.kinds) {
      if (!_done.contains(k)) return k;
    }
    return null;
  }

  bool get _grid => widget.kinds.every((k) => k == 'media' || k == 'gif');

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(ChatMediaList old) {
    super.didUpdateWidget(old);
    if (old.chat.id != widget.chat.id || !listEquals(old.kinds, widget.kinds)) {
      _items.clear();
      _next.clear();
      _done.clear();
      _loaded = false;
      _error = null;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final chat = widget.chat.id;
    try {
      // A kind with nothing (more) in it hands over to the next, so one tap or scroll always shows something new.
      var added = 0;
      while (added == 0) {
        final kind = _current;
        if (kind == null) break;
        final p = await widget.api.library(chat, kind: kind, before: _next[kind] ?? '');
        if (!mounted || chat != widget.chat.id) return;
        _items.addAll(p.items);
        added += p.items.length;
        _next[kind] = p.next;
        if (p.next.isEmpty) _done.add(kind);
      }
      if (mounted) setState(() => _loaded = true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  BridgedMessage _asMessage(LibraryItem it) => BridgedMessage(
    id: it.messageId,
    chatId: widget.chat.id,
    sender: it.sender,
    kind: _messageKind(it),
    body: '',
    ts: it.ts,
    media: it.media,
  );

  String _messageKind(LibraryItem it) {
    final m = it.media?.mime ?? '';
    if (m.startsWith('image/')) return 'image';
    if (m.startsWith('video/')) return 'video';
    if (m.startsWith('audio/')) return 'audio';
    return 'file';
  }

  void _open(LibraryItem it) {
    showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MessageMediaView(message: _asMessage(it), api: widget.api, foreground: Theme.of(c).colorScheme.onSurface),
              TextButton(onPressed: () => Navigator.pop(c), child: Text(exploreText(c, 'Close', 'بستن'))),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator(strokeWidth: 2)
            : TextButton(
                onPressed: () => unawaited(_load()),
                child: Text(exploreText(context, 'Could not load. Try again', 'بارگیری نشد. دوباره')),
              ),
      );
    }
    if (_items.isEmpty) {
      return Center(child: Text(exploreText(context, 'Nothing here yet', 'هنوز چیزی نیست')));
    }
    final more = _current != null;
    final footer = more
        ? Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : TextButton(
                      onPressed: () => unawaited(_load()),
                      child: Text(_error == null ? exploreText(context, 'Load more', 'بیشتر') : exploreText(context, 'Could not load. Try again', 'بارگیری نشد. دوباره')),
                    ),
            ),
          )
        : const SizedBox.shrink();
    if (_grid) {
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 96, mainAxisSpacing: 3, crossAxisSpacing: 3),
              itemCount: _items.length,
              itemBuilder: (c, i) => _Tile(item: _items[i], api: widget.api, chat: widget.chat.id, onTap: () => _open(_items[i])),
            ),
          ),
          SliverToBoxAdapter(child: footer),
        ],
      );
    }
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _items.length + 1,
      itemBuilder: (c, i) {
        if (i == _items.length) return footer;
        final it = _items[i];
        if (it.kind == 'links' || it.url.isNotEmpty && it.media == null) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.link_rounded),
            title: Text(it.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: it.text.isEmpty ? null : Text(it.text, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () async {
              final u = Uri.tryParse(it.url);
              if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
            },
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: MessageMediaView(message: _asMessage(it), api: widget.api, foreground: Theme.of(c).colorScheme.onSurface),
          ),
        );
      },
    );
  }
}

/// One square of the media grid: a picture, or a marked tile for a video or GIF (clips are not all started at once).
class _Tile extends StatelessWidget {
  const _Tile({
    required this.item,
    required this.api,
    required this.chat,
    required this.onTap,
  });
  final LibraryItem item;
  final MessengerApi api;
  final String chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = item.media;
    final scheme = Theme.of(context).colorScheme;
    final video = (m?.mime ?? '').startsWith('video/');
    return InkWell(
      onTap: onTap,
      child: ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: video || m == null
            ? Center(
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  size: 34,
                  color: scheme.onSurfaceVariant,
                ),
              )
            : FutureBuilder<String>(
                future: api.mediaUrl(m.url, chat: chat),
                builder: (c, s) => s.hasData
                    ? Image(
                        image: cachedNetworkImage(s.data!, cacheWidth: 240),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.broken_image_outlined,
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
      ),
    );
  }
}
