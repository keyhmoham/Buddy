import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/cached_image.dart';
import '../../core/network/messenger_api.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/messenger.dart';
import '../explore/explore_text.dart';
import 'chat/media_view.dart';

/// What a chat has shared, sorted the way the node sorts it (media, GIFs, audio, voice, files, documents, links). Nothing is
/// stored: the node reads the chat's history from its network each time a page is asked for.
class SharedMediaPage extends StatefulWidget {
  const SharedMediaPage({super.key, required this.api, required this.chat});
  final MessengerApi api;
  final BridgedChat chat;

  @override
  State<SharedMediaPage> createState() => _SharedMediaPageState();
}

const _kinds = <(String, String, String)>[
  ('media', 'Media', 'رسانه'),
  ('gif', 'GIFs', 'گیف'),
  ('audio', 'Audio', 'صدا'),
  ('voice', 'Voice', 'پیام صوتی'),
  ('files', 'Files', 'فایل'),
  ('docs', 'Documents', 'سند'),
  ('links', 'Links', 'پیوند'),
];

class _SharedMediaPageState extends State<SharedMediaPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: _kinds.length,
    vsync: this,
  );
  final Map<String, List<LibraryItem>> _items = {};
  final Map<String, String> _next = {};
  final Map<String, bool> _loading = {};
  final Map<String, String?> _error = {};
  Map<String, int> _counts = const {};

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) unawaited(_load(_kinds[_tabs.index].$1));
    });
    unawaited(_load(_kinds.first.$1));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load(String kind, {bool more = false}) async {
    if (_loading[kind] == true || (!more && _items.containsKey(kind))) return;
    setState(() => _loading[kind] = true);
    try {
      final p = await widget.api.library(
        widget.chat.id,
        kind: kind,
        before: more ? (_next[kind] ?? '') : '',
      );
      if (!mounted) return;
      setState(() {
        _items[kind] = [
          ...(more ? _items[kind] ?? const [] : const <LibraryItem>[]),
          ...p.items,
        ];
        _next[kind] = p.next;
        if (p.counts.isNotEmpty) _counts = {..._counts, ...p.counts};
        _error[kind] = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error[kind] = '$e');
    } finally {
      if (mounted) setState(() => _loading[kind] = false);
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
              MessageMediaView(
                message: _asMessage(it),
                api: widget.api,
                foreground: Theme.of(c).colorScheme.onSurface,
              ),
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(exploreText(c, 'Close', 'بستن')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chat.title, overflow: TextOverflow.ellipsis),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            for (final k in _kinds)
              Tab(
                text:
                    '${exploreText(context, k.$2, k.$3)}${(_counts[k.$1] ?? 0) > 0 ? ' ${_counts[k.$1]}' : ''}',
              ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [for (final k in _kinds) _tab(k.$1)],
      ),
    );
  }

  Widget _tab(String kind) {
    final items = _items[kind];
    if (items == null) {
      final err = _error[kind];
      return Center(
        child: err == null
            ? const CircularProgressIndicator(strokeWidth: 2)
            : TextButton(
                onPressed: () => unawaited(_load(kind)),
                child: Text(
                  exploreText(
                    context,
                    'Could not load. Try again',
                    'بارگیری نشد. دوباره',
                  ),
                ),
              ),
      );
    }
    if (items.isEmpty)
      return Center(
        child: Text(exploreText(context, 'Nothing here yet', 'هنوز چیزی نیست')),
      );
    final more = (_next[kind] ?? '').isNotEmpty;
    final footer = more
        ? Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Center(
              child: _loading[kind] == true
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : TextButton(
                      onPressed: () => unawaited(_load(kind, more: true)),
                      child: Text(exploreText(context, 'Load more', 'بیشتر')),
                    ),
            ),
          )
        : const SizedBox.shrink();
    if (kind == 'media' || kind == 'gif') {
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(2),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 120,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: items.length,
              itemBuilder: (c, i) => _Tile(
                item: items[i],
                api: widget.api,
                chat: widget.chat.id,
                onTap: () => _open(items[i]),
              ),
            ),
          ),
          SliverToBoxAdapter(child: footer),
        ],
      );
    }
    return ListView.builder(
      itemCount: items.length + 1,
      itemBuilder: (c, i) {
        if (i == items.length) return footer;
        final it = items[i];
        if (kind == 'links') {
          return ListTile(
            leading: const Icon(Icons.link_rounded),
            title: Text(it.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: it.text.isEmpty
                ? null
                : Text(it.text, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () async {
              final u = Uri.tryParse(it.url);
              if (u != null)
                await launchUrl(u, mode: LaunchMode.externalApplication);
            },
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: MessageMediaView(
              message: _asMessage(it),
              api: widget.api,
              foreground: Theme.of(c).colorScheme.onSurface,
            ),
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
