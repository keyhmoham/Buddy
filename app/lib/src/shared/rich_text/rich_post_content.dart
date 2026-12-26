import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/design_palette.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/code_highlight.dart';
import '../../design/widgets/skeleton.dart';
import '../media/audio_bubble.dart';
import '../media/video_bubble.dart';
import '../widgets/network_content_image.dart';
import 'rich_post_blocks.dart';
import 'rich_post_cards.dart';
import 'rich_post_chart.dart';
import 'rich_post_inline.dart';
import 'rich_post_parser.dart';
import '../../design/widgets/corner_clip.dart';
import '../../design/theme/shapes.dart';

/// What a post links to inside the app. The app points [openAccount] at its
/// profile panel once it has one, so a forwarded post's author opens from
/// wherever the post shows (the feed, a chat).
abstract final class PostLinks {
  static void Function(BuildContext context, String accountId, String handle)?
      openAccount;

  /// Opens the profile of [accountId] (known as [handle]) when the app can.
  static void open(BuildContext context, String accountId, String handle) {
    if (accountId.isEmpty) return;
    openAccount?.call(context, accountId, handle);
  }
}

/// What a host's `resolveUrl` returns for media it will not load. The block then
/// says so instead of fetching: an address written by someone else (or by an
/// agent that read someone else's message) must not make the app request it.
const blockedMediaUrl = 'blocked://external-media';

/// A line standing in for media that was not loaded.
class _BlockedMedia extends StatelessWidget {
  const _BlockedMedia();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: context.insets(const EdgeInsets.only(bottom: 8)),
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
      decoration: ShapeDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        shape: context.style.shapeOf(context.corners(12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(AppIcons.shield, size: context.iconSize(16), color: scheme.onSurfaceVariant),
        SizedBox(width: context.space(6)),
        Flexible(
          child: Text(context.l10n.mediaFromAnotherSiteIsNot,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant)),
        ),
      ]),
    );
  }
}

/// The text of a post or a message: the line height is the one of the place it
/// stands in, so an agent's answer and a bubble each keep their own.
TextStyle _bodyText(BuildContext context) => TextStyle(
  fontSize: context.text.body,
  height: math.max(1.5, DefaultTextStyle.of(context).style.height ?? 0),
);

/// Caps nested `:::post` / forward expansion in the widget tree so a hostile
/// or cyclic body cannot blow the stack during chat/feed build (release
/// [ErrorWidget] = grey box over the message list).
const _richPostMaxDepth = 6;

/// Renders an extended-markdown post body into styled, professional widgets:
/// formatted text, headings, lists, quotes, code, tables, images, video, audio,
/// charts and user/agent/tool/space cards.
class RichPostContent extends StatelessWidget {
  const RichPostContent(this.source,
      {super.key,
      this.headers = const {},
      this.resolveUrl,
      this.onLinkTap,
      this.depth = 0,
      this.trusted = true});

  final String source;
  final Map<String, String> headers;

  /// False for text someone else wrote (a message from a messenger network):
  /// it is drawn for its formatting only and never fetches anything, see
  /// [parseRichMarkdown].
  final bool trusted;

  /// Turns a markup media address (file id, `/v1/files/…`, relative path)
  /// into an absolute URL the network image/player can load.
  final String Function(String url)? resolveUrl;
  final Future<void> Function(String link)? onLinkTap;

  /// Nesting depth for `:::post` forwards; callers outside forwards leave 0.
  final int depth;

  String _url(String raw) => resolveUrl?.call(raw) ?? raw;

  @override
  Widget build(BuildContext context) {
    if (depth > _richPostMaxDepth) {
      return _plainFallback(context, source);
    }
    List<PostBlock> blocks;
    try {
      blocks = parseRichMarkdown(source, trusted: trusted);
    } catch (_) {
      return _plainFallback(context, source);
    }
    if (blocks.isEmpty) return const SizedBox.shrink();
    try {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, block) in blocks.indexed)
          _BlockView(block,
              last: i == blocks.length - 1,
              headers: headers,
              resolveUrl: _url,
              onLinkTap: onLinkTap,
              depth: depth),
      ]);
    } catch (_) {
      return _plainFallback(context, source);
    }
  }

  static Widget _plainFallback(BuildContext context, String source) {
    final text = source.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 6)),
      child: Text(text,
          style: _bodyText(context)),
    );
  }
}

class _BlockView extends StatelessWidget {
  const _BlockView(this.block,
      {required this.headers,
      required this.resolveUrl,
      this.onLinkTap,
      this.last = false,
      this.depth = 0});
  final PostBlock block;

  /// Nothing follows it, so it leaves no space beneath.
  final bool last;
  final Map<String, String> headers;
  final String Function(String url) resolveUrl;
  final Future<void> Function(String link)? onLinkTap;
  final int depth;

  List<InlineToken> get _run =>
      block.inline.isNotEmpty ? block.inline.first : const [];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (block.kind) {
      case BlockKind.heading:
        final level = block.level ?? 2;
        final size = level == 1
            ? context.text.heading
            : level == 2
                ? context.text.lead
                : context.text.body;
        return Padding(
          padding: context.insets(const EdgeInsets.only(top: 8, bottom: 4)),
          child: Text.rich(
              inline(context, _run,
                  onLinkTap: onLinkTap,
                  headers: headers,
                  resolveUrl: resolveUrl,
                  fontSize: size),
              style: TextStyle(
                  fontSize: size,
                  fontWeight: context.weight(700),
                  color: scheme.onSurface,
                  height: 1.3)),
        );
      case BlockKind.paragraph:
        return Padding(
          padding: context.insets(EdgeInsets.only(bottom: last ? 0 : 6)),
          child: Text.rich(
              inline(context, _run,
                  onLinkTap: onLinkTap,
                  headers: headers,
                  resolveUrl: resolveUrl),
              style: _bodyText(context)),
        );
      case BlockKind.bulletList:
      case BlockKind.orderedList:
        return Padding(
          padding: context.insetsDirectional(EdgeInsetsDirectional.only(bottom: last ? 0 : 6)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < block.inline.length; i++)
              Padding(
                padding: EdgeInsets.zero,
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          block.kind == BlockKind.bulletList
                              ? '•  '
                              : '${i + 1}.  ',
                          style: _bodyText(context)),
                      Expanded(
                          child: Text.rich(
                              inline(context, block.inline[i],
                                  onLinkTap: onLinkTap,
                                  headers: headers,
                                  resolveUrl: resolveUrl),
                              style: _bodyText(context))),
                    ]),
              ),
          ]),
        );
      case BlockKind.callout:
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: CalloutCard(
            tone: block.tone,
            lines: block.inline,
            onLinkTap: onLinkTap,
            headers: headers,
            resolveUrl: resolveUrl,
          ),
        );
      case BlockKind.quote:
        return Container(
          margin: context.insets(const EdgeInsets.only(bottom: 6)),
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
          decoration: BoxDecoration(
            color: context.surfaceColor(SurfaceRole.inset),
            borderRadius: context.corners(12),
            border: BorderDirectional(start: BorderSide(color: scheme.primary, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in block.inline)
                Text.rich(
                    inline(context, line,
                        onLinkTap: onLinkTap,
                        headers: headers,
                        resolveUrl: resolveUrl),
                    style: _bodyText(context).copyWith(
                        color: context.palette.secondary)),
            ],
          ),
        );
      case BlockKind.code:
        final brightness = Theme.of(context).brightness;
        final palette = CodeHighlight.palette(brightness);
        return Container(
          width: double.infinity,
          margin: context.insets(const EdgeInsets.only(bottom: 6)),
          padding: context.insets(const EdgeInsets.all(10)),
          decoration: ShapeDecoration(
            color: CodeHighlight.background(brightness),
            shape: context.style.shapeOf(context.corners(12), side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .4))),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (block.language.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 6)),
                child: Text(block.language,
                    style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                        color: palette['comment'])),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text.rich(
                  TextSpan(
                      children: CodeHighlight.spans(
                          block.code ?? '', block.language, palette)),
                  style: TextStyle(
                      fontSize: context.text.label,
                      fontFamily: 'monospace',
                      height: 1.4,
                      color: palette['root'])),
            ),
          ]),
        );
      case BlockKind.divider:
        return Divider(
            height: 20, color: scheme.outlineVariant.withValues(alpha: .5));
      case BlockKind.table:
        final grid = block.cells ??
            [
              for (final row in block.rows ?? const <List<InlineToken>>[])
                [for (final cell in row) [cell]],
            ];
        if (grid.isEmpty) return const SizedBox.shrink();
        final columns = grid.fold<int>(0, (n, row) => row.length > n ? row.length : n);
        return Container(
          margin: context.insets(const EdgeInsets.only(bottom: 8)),
          clipBehavior: Clip.antiAlias,
          decoration: context.surfaceDecoration(
              SurfaceRole.card,
              borderRadius: context.corners(12)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                for (var r = 0; r < grid.length; r++)
                  TableRow(
                    decoration: r == 0
                        ? BoxDecoration(
                            color: scheme.primary.withValues(alpha: .12))
                        : null,
                    children: [
                      for (var c = 0; c < columns; c++)
                        Padding(
                          padding: context.insets(const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 5)),
                          child: Text.rich(
                              inline(
                                  context,
                                  c < grid[r].length
                                      ? grid[r][c]
                                      : const <InlineToken>[],
                                  onLinkTap: onLinkTap,
                                  headers: headers,
                                  resolveUrl: resolveUrl),
                              style: TextStyle(
                                  fontSize: context.text.label,
                                  fontWeight: r == 0
                                      ? context.weight(700)
                                      : context.weight(500))),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      case BlockKind.chart:
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: ChartWidget(block.chart ?? const {}),
        );
      case BlockKind.image:
        final raw = block.url ?? '';
        if (raw.isEmpty) return const SizedBox.shrink();
        final url = resolveUrl(raw);
        if (url == blockedMediaUrl) return const _BlockedMedia();
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: CornerClip(
            corners: context.corners(12),
            child: NetworkContentImage(
                url: url,
                headers: headers,
                fit: BoxFit.fitWidth,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) =>
                    mediaFallback(AppIcons.image, context.l10n.image2(raw)),
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const SkeletonBox(
                        width: double.infinity, height: 180, radius: 0),
                width: double.infinity),
          ),
        );
      case BlockKind.video:
        final raw = block.url ?? '';
        if (raw.isEmpty) return const SizedBox.shrink();
        final url = resolveUrl(raw);
        if (url == blockedMediaUrl) return const _BlockedMedia();
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: LayoutBuilder(
              builder: (context, box) => VideoBubble(
                  url: url,
                  headers: mediaRequestHeaders(url, headers),
                  radius: 12,
                  width: box.maxWidth.isFinite ? box.maxWidth : 320)),
        );
      case BlockKind.audio:
        final raw = block.url ?? '';
        if (raw.isEmpty) return const SizedBox.shrink();
        final url = resolveUrl(raw);
        if (url == blockedMediaUrl) return const _BlockedMedia();
        return Container(
          margin: context.insets(const EdgeInsets.only(bottom: 8)),
          padding: context.insets(const EdgeInsets.all(10)),
          decoration: ShapeDecoration(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: context.style.shapeOf(context.corners(12))),
          child: LayoutBuilder(
              builder: (context, box) => AudioBubble(
                  url: url,
                  headers: mediaRequestHeaders(url, headers),
                  mime: '',
                  durationLabel: 'audio',
                  voice: false,
                  width: box.maxWidth.isFinite
                      ? (box.maxWidth - 60).clamp(120.0, 420.0)
                      : 220)),
        );
      case BlockKind.card:
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: InfoCard(block.card ?? const PostCard(CardKind.user, '')),
        );
      case BlockKind.forward:
        return Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 6)),
          child: ForwardedPost(block.data ?? const {},
              headers: headers,
              resolveUrl: resolveUrl,
              onLinkTap: onLinkTap,
              depth: depth),
        );
    }
  }

}

Widget mediaFallback(IconData icon, String label) =>
    Builder(builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        height: 140,
        alignment: Alignment.center,
        color: context.surfaceColor(SurfaceRole.inset),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: context.iconSize(30), color: scheme.onSurfaceVariant),
          SizedBox(height: context.space(6)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant)),
        ]),
      );
    });

