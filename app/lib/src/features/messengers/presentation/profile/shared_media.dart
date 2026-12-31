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
import '../../../../shared/navigation/app_paths.dart';
import '../../../../shared/navigation/app_routes.dart';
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

  void _open(BuildContext context, {bool links = false}) =>
      unawaited(AppRoutes.current.open(context, AppPaths.chatMedia(chat.platform, chat.id, links: links)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shared = ref.watch(sharedMediaProvider((api: api, chat: chat.id))).value;
    if (shared == null) return const SizedBox.shrink();
    final shown = shared.media.take(_shown).toList();
    final count = shared.links.counts['links'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shown.isNotEmpty) ...[
          SectionTitle(_media(context), more: inlineText(context, 'More', 'بیشتر'), onMore: () => _open(context)),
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
                            child: LibraryTile(item: shown[i], api: api, chat: chat),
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
                    ? inlineText(context, count == 1 ? '1 link' : '$count links', '${persianDigits('$count')} پیوند')
                    : _links(context),
                subtitle: Text(
                  inlineText(context, 'In this chat', 'در این گفتگو'),
                  style: AppRow.subtitleStyle(context),
                ),
                end: const RowArrow(),
                onTap: () => _open(context, links: true),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

String _media(BuildContext context) => inlineText(context, 'Media', 'رسانه');
String _links(BuildContext context) => inlineText(context, 'Links', 'پیوندها');

/// All the pictures and videos of a chat, or all its links.
class SharedMediaPage extends StatelessWidget {
  const SharedMediaPage({super.key, required this.api, required this.chat, this.links = false});
  final MessengerApi api;
  final BridgedChat chat;
  final bool links;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PageAppBar(title: Text(links ? _links(context) : _media(context))),
    body: Padding(
      padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
      child: ChatMediaList(api: api, chat: chat, kinds: links ? const ['links'] : const ['media', 'gif']),
    ),
  );
}
