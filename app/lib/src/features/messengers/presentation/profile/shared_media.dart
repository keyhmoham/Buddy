import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../data/network_reads.dart';
import '../chat_media_list.dart';

/// The newest pictures of a chat on its profile, with a way to all of them and
/// to its links. Draws nothing until the network answered, and nothing when it
/// has none.
class SharedMedia extends ConsumerWidget {
  const SharedMedia({super.key, required this.api, required this.chat});
  final MessengerApi api;
  final BridgedChat chat;

  static const _shown = 3;

  void _open(BuildContext context, String title, List<String> kinds) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: PageAppBar(title: Text(title)),
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: ChatMediaList(
              api: api,
              chat: chat,
              kinds: kinds,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shared = ref.watch(sharedMediaProvider((api: api, chat: chat.id))).value;
    if (shared == null) return const SizedBox.shrink();
    final shown = shared.media.take(_shown).toList();
    final media = inlineText(context, 'Media', 'رسانه');
    final links = inlineText(context, 'Links', 'پیوندها');
    final count = shared.links.counts['links'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shown.isNotEmpty) ...[
          SectionTitle(
            media,
            more: inlineText(context, 'More', 'بیشتر'),
            onMore: () => _open(context, media, const ['media', 'gif']),
          ),
          Row(
            children: [
              for (var i = 0; i < _shown; i++) ...[
                if (i > 0) SizedBox(width: context.space(6)),
                Expanded(
                  child: i >= shown.length
                      ? const SizedBox.shrink()
                      : SizedBox(
                          height: 108,
                          child: CornerClip(
                            corners: context.corners(AppShape.control),
                            child: LibraryTile(
                              item: shown[i],
                              api: api,
                              chat: chat,
                            ),
                          ),
                        ),
                ),
              ],
            ],
          ),
        ],
        if (shared.links.items.isNotEmpty) ...[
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
                onTap: () => _open(context, links, const ['links']),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
