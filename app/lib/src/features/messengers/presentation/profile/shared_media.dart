import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_message.dart';
import '../chat_media_list.dart';

/// The newest pictures of a chat on its profile, with a way to all of them and
/// to its links. Draws nothing until the network answered, and nothing when it
/// has none.
class SharedMedia extends StatefulWidget {
  const SharedMedia({super.key, required this.api, required this.chat});
  final MessengerApi api;
  final BridgedChat chat;

  @override
  State<SharedMedia> createState() => _SharedMediaState();
}

class _SharedMediaState extends State<SharedMedia> {
  static const _shown = 3;
  List<LibraryItem> _media = const [];
  LibraryPage _links = const LibraryPage();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<LibraryPage> _page(String kind, int limit) async {
    try {
      return await widget.api.library(widget.chat.id, kind: kind, limit: limit);
    } catch (_) {
      // A network without this kind: the profile says nothing about it.
      return const LibraryPage();
    }
  }

  Future<void> _load() async {
    final (media, links) = await (_page('media', _shown), _page('links', 1)).wait;
    if (!mounted) return;
    setState(() {
      _media = [
        for (final it in media.items)
          if (it.media != null) it,
      ].take(_shown).toList();
      _links = links;
    });
  }

  void _open(String title, List<String> kinds) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: PageAppBar(title: Text(title)),
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: ChatMediaList(
              api: widget.api,
              chat: widget.chat,
              kinds: kinds,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final media = inlineText(context, 'Media', 'رسانه');
    final links = inlineText(context, 'Links', 'پیوندها');
    final count = _links.counts['links'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_media.isNotEmpty) ...[
          SectionTitle(
            media,
            more: inlineText(context, 'More', 'بیشتر'),
            onMore: () => _open(media, const ['media', 'gif']),
          ),
          Row(
            children: [
              for (var i = 0; i < _shown; i++) ...[
                if (i > 0) SizedBox(width: context.space(6)),
                Expanded(
                  child: i >= _media.length
                      ? const SizedBox.shrink()
                      : SizedBox(
                          height: 108,
                          child: CornerClip(
                            corners: context.corners(AppShape.control),
                            child: LibraryTile(
                              item: _media[i],
                              api: widget.api,
                              chat: widget.chat,
                            ),
                          ),
                        ),
                ),
              ],
            ],
          ),
        ],
        if (_links.items.isNotEmpty) ...[
          SizedBox(height: context.space(12)),
          ListCard(
            children: [
              AppRow(
                key: const ValueKey('profile-links'),
                leading: const IconTile(AppIcons.link),
                title: count > 0
                    ? inlineText(
                        context,
                        count == 1 ? '1 link' : '$count links',
                        '${persianDigits('$count')} پیوند',
                      )
                    : links,
                subtitle: Text(
                  inlineText(context, 'In this chat', 'در این گفتگو'),
                  style: AppRow.subtitleStyle(context),
                ),
                end: const RowArrow(),
                onTap: () => _open(links, const ['links']),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
