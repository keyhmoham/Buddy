import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/network/cached_image.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_message.dart';
import 'chat/media_view.dart';
import '../../../design/widgets/corner_clip.dart';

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
  final ScrollController _scroll = ScrollController();

  /// Bumped when the chat or the tab changes, so an answer to the old question is dropped.
  int _gen = 0;

  /// A small chunk per request, so each one comes back fast; the next is asked for by itself as the list nears its end.
  static const _chunk = 30;

  /// A failed chunk is asked again quietly this many times (a busy network answers on the second try) before it is shown.
  static const _quietRetries = 2;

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
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ChatMediaList old) {
    super.didUpdateWidget(old);
    if (old.chat.id != widget.chat.id || !listEquals(old.kinds, widget.kinds)) {
      _gen++;
      _loading = false;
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
    final gen = _gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    final chat = widget.chat.id;
    Object? failure;
    // A kind with nothing (more) in it hands over to the next, so one tap or scroll always shows something new.
    var added = 0;
    try {
      while (added == 0) {
        final kind = _current;
        if (kind == null) break;
        LibraryPage? p;
        for (var attempt = 0;; attempt++) {
          try {
            p = await widget.api.library(chat, kind: kind, before: _next[kind] ?? '', limit: _chunk);
            break;
          } catch (e) {
            if (gen != _gen || !mounted) return;
            if (attempt >= _quietRetries) rethrow;
            await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
            if (gen != _gen || !mounted) return;
          }
        }
        if (!mounted || gen != _gen) return;
        _items.addAll(p.items);
        added += p.items.length;
        _next[kind] = p.next;
        if (p.next.isEmpty) _done.add(kind);
      }
    } catch (e) {
      failure = e;
    }
    if (!mounted || gen != _gen) return;
    setState(() {
      _loading = false;
      if (failure != null) {
        _error = failure is GatewayException ? failure.message : '$failure';
      } else {
        _loaded = true;
      }
    });
    if (failure == null) _fillMore();
  }

  /// Asks for the next chunk by itself while the list is shorter than the screen or the person is near its end.
  void _fillMore() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loading || _error != null || _current == null || !_loaded) return;
      if (!_scroll.hasClients) return;
      final pos = _scroll.position;
      if (pos.maxScrollExtent <= 0 || pos.extentAfter < 600) unawaited(_load());
    });
  }

  BridgedMessage _asMessage(LibraryItem it) => BridgedMessage(
    id: it.messageId,
    chatId: widget.chat.id,
    sender: it.sender,
    kind: _messageKind(it.media),
    body: '',
    ts: it.ts,
    media: it.media,
  );

  Widget _errorView(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if ((_error ?? '').isNotEmpty)
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md)),
              child: Text(_error!, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ),
          TextButton(onPressed: () => unawaited(_load()), child: Text(inlineText(context, 'Could not load. Try again', 'بارگیری نشد. دوباره'))),
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2) : _errorView(context));
    }
    if (_items.isEmpty) {
      return Center(child: Text(inlineText(context, 'Nothing here yet', 'هنوز چیزی نیست')));
    }
    final more = _current != null;
    // The next chunk is asked for by itself; the button is only for a chunk that failed.
    final footer = more
        ? Padding(
            padding: context.insets(const EdgeInsets.all(AppSpacing.sm)),
            child: Center(child: _error == null ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : _errorView(context)),
          )
        : const SizedBox.shrink();
    final Widget list;
    if (_grid) {
      list = CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 128, mainAxisSpacing: 6, crossAxisSpacing: 6),
              itemCount: _items.length,
              itemBuilder: (c, i) => CornerClip(corners: context.corners(AppShape.control), child: LibraryTile(item: _items[i], api: widget.api, chat: widget.chat)),
            ),
          ),
          SliverToBoxAdapter(child: footer),
        ],
      );
    } else {
      list = ListView.builder(
        controller: _scroll,
        padding: EdgeInsets.zero,
        itemCount: _items.length + 1,
        itemBuilder: (c, i) {
          if (i == _items.length) return footer;
          final it = _items[i];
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
              child: MessageMediaView(message: _asMessage(it), api: widget.api, foreground: Theme.of(c).colorScheme.onSurface),
            ),
          );
        },
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 600 && more && !_loading && _error == null) unawaited(_load());
        return false;
      },
      child: list,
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
                        errorBuilder: (_, __, ___) => Icon(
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
