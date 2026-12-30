import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/media/open_media.dart';
import '../chat/message_text.dart';
import '../row_avatar.dart';
import 'found_sheets.dart';

/// A post of a network as Tooti draws it: who wrote it, the text with its links, every picture, the video, the web page it
/// points to and the post it quotes. [main] is the post its page is about: larger, and not a way to itself.
class FoundPostView extends StatelessWidget {
  const FoundPostView({
    super.key,
    required this.post,
    required this.api,
    required this.onOpen,
    required this.onLink,
    this.bar,
    this.main = false,
  });
  final Found post;
  final MessengerApi api;

  /// Opens the page of a post, a person or a quoted thing.
  final void Function(Found found) onOpen;
  final void Function(String url) onLink;
  final bool main;

  /// The row of things to do with the post; without it, only its counts show.
  final Widget Function(Found post)? bar;

  Found get _author => Found(
    kind: FindKinds.people,
    id: post.author,
    title: post.title,
    handle: post.handle,
    avatar: post.avatar,
    verified: post.verified,
    open: 'page',
  );

  @override
  Widget build(BuildContext context) {
    final h = post, m = h.message;
    final scheme = Theme.of(context).colorScheme;
    final quiet = TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant);
    final author = h.author.isEmpty ? null : () => onOpen(_author);
    final note = h.pinned
        ? (AppIcons.pinFilled, inlineText(context, 'Pinned', 'سنجاق‌شده'))
        : h.by.isNotEmpty
        ? (AppIcons.repeat, inlineText(context, 'Reposted by ${isolated(h.by)}', 'بازنشر ${isolated(h.by)}'))
        : null;
    final text = m == null ? '' : m.body.trim();
    return InkWell(
      onTap: main ? null : () => onOpen(h),
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 14, 12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note != null)
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 8)),
                child: Row(
                  children: [
                    Icon(note.$1, size: context.iconSize(14), color: scheme.onSurfaceVariant),
                    SizedBox(width: context.space(6)),
                    Expanded(
                      child: Text(
                        note.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: quiet.copyWith(fontWeight: context.weight(600)),
                      ),
                    ),
                  ],
                ),
              ),
            InkWell(
              onTap: author,
              customBorder: context.style.shapeOf(context.corners(12)),
              child: Row(
                children: [
                  RowAvatar(name: h.title, url: h.avatar.isEmpty ? null : api.mediaUrl(h.avatar), size: main ? 44 : 36),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _NameLine(
                          name: h.title,
                          verified: h.verified,
                          size: main ? context.text.body : context.text.label,
                        ),
                        Text(
                          [
                            if (h.handle.isNotEmpty) isolated('@${h.handle.replaceFirst('@', '')}'),
                            if (m != null) foundWhen(context, m.ts),
                          ].where((s) => s.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: quiet,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (text.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 10)),
                child: _Text(message: m!, size: main ? context.text.lead : context.text.body, onLink: onLink),
              ),
            FoundPostMedia(post: h, api: api),
            if (h.card case final FoundCard c when c.url.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 10)),
                child: _CardView(card: c, api: api, onTap: () => onLink(c.url)),
              ),
            if (h.quote case final Found q)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 10)),
                child: _QuoteView(quote: q, api: api, onTap: () => onOpen(q)),
              ),
            if (bar != null && h.can.isNotEmpty)
              bar!(h)
            else if (FoundCounts.any(h))
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 10)),
                child: FoundCounts(hit: h, size: main ? context.text.label : context.text.small),
              ),
          ],
        ),
      ),
    );
  }
}

class _NameLine extends StatelessWidget {
  const _NameLine({required this.name, required this.verified, required this.size});
  final String name;
  final bool verified;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          name,
          textDirection: textDirectionOf(name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, fontWeight: context.weight(700)),
        ),
      ),
      if (verified)
        Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 4)),
          child: Icon(
            AppIcons.badgeCheck,
            size: size,
            color: Theme.of(context).colorScheme.primary,
            semanticLabel: inlineText(context, 'Verified', 'تأیید شده'),
          ),
        ),
    ],
  );
}

/// The text in its own direction, whatever the page's.
class _Text extends StatelessWidget {
  const _Text({required this.message, required this.size, required this.onLink});
  final BridgedMessage message;
  final double size;
  final void Function(String url) onLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: textDirectionOf(message.body),
      child: NetworkMessageText(
        body: message.body,
        html: message.html,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: size, height: 1.45, color: scheme.onSurface),
        linkColor: scheme.primary,
        onOpenLink: (u) => onLink('$u'),
      ),
    );
  }
}

/// The pictures or the video of a post, under a cover when the network marked it sensitive.
class FoundPostMedia extends StatelessWidget {
  const FoundPostMedia({super.key, required this.post, required this.api});
  final Found post;
  final MessengerApi api;

  static bool any(Found h) => h.album.isNotEmpty || h.message?.media != null;

  @override
  Widget build(BuildContext context) {
    final media = post.message?.media;
    final all = post.album.isNotEmpty ? post.album : [?media];
    if (all.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 10)),
      child: SensitiveCover(
        covered: post.sensitive,
        child: CornerClip(
          corners: context.corners(16),
          child: LayoutBuilder(
            builder: (context, box) => post.message?.kind == 'video' && media != null
                ? _video(context, media, box.maxWidth)
                : _album(context, all, box.maxWidth),
          ),
        ),
      ),
    );
  }

  static double _heightOf(BridgedMedia m, double width) =>
      m.width > 0 && m.height > 0 ? (width * m.height / m.width).clamp(120.0, 460.0) : width * .62;

  Widget _picture(BuildContext context, BridgedMedia m) {
    final url = api.mediaUrl(m.url) ?? '';
    return Semantics(
      image: true,
      label: m.name,
      child: GestureDetector(
        onTap: () => openMediaUrl(context, url: url, name: m.name, mime: m.mime, size: m.size),
        child: FoundPicture(url: url, cacheWidth: 1000),
      ),
    );
  }

  Widget _video(BuildContext context, BridgedMedia m, double width) => Semantics(
    button: true,
    label: inlineText(context, 'Play the video', 'پخش ویدیو'),
    child: GestureDetector(
      key: const ValueKey('found-video'),
      onTap: () => openMediaUrl(context, url: api.mediaUrl(m.url) ?? '', name: m.name, mime: m.mime, size: m.size),
      child: SizedBox(
        width: width,
        height: _heightOf(m, width),
        child: Stack(
          fit: StackFit.expand,
          alignment: Alignment.center,
          children: [
            if (post.card?.picture.isNotEmpty ?? false)
              FoundPicture(url: api.mediaUrl(post.card!.picture) ?? '', cacheWidth: 1000)
            else
              const ColoredBox(color: Colors.black87),
            const Center(child: PlayMark(size: 56)),
          ],
        ),
      ),
    ),
  );

  /// One picture as it is; two side by side; three as one and two; four and more in a square.
  Widget _album(BuildContext context, List<BridgedMedia> all, double width) {
    if (all.length == 1) {
      return SizedBox(width: width, height: _heightOf(all.first, width), child: _picture(context, all.first));
    }
    const gap = SizedBox.square(dimension: 3);
    Widget row(List<BridgedMedia> l) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < l.length; i++) ...[if (i > 0) gap, Expanded(child: _picture(context, l[i]))],
      ],
    );
    if (all.length == 3) {
      return SizedBox(
        height: width * .66,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _picture(context, all[0])),
            gap,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _picture(context, all[1])),
                  gap,
                  Expanded(child: _picture(context, all[2])),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final rows = [for (var i = 0; i < all.length; i += 2) all.sublist(i, i + 2 > all.length ? all.length : i + 2)];
    return SizedBox(
      height: width * (rows.length == 1 ? .5 : .4 * rows.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[if (i > 0) gap, Expanded(child: row(rows[i]))],
        ],
      ),
    );
  }
}

ShapeDecoration _frame(BuildContext context) => ShapeDecoration(
  color: context.surfaceColor(SurfaceRole.inset),
  shape: context.style.shapeOf(
    context.corners(16),
    side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .6)),
  ),
);

/// The web page a post points to. It is outside the network, so it opens in the browser.
class _CardView extends StatelessWidget {
  const _CardView({required this.card, required this.api, required this.onTap});
  final FoundCard card;
  final MessengerApi api;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final host = Uri.tryParse(card.url)?.host.replaceFirst('www.', '') ?? '';
    final title = card.title.isEmpty ? host : card.title;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _frame(context),
        child: Row(
          children: [
            if (card.picture.isNotEmpty)
              SizedBox(width: 92, height: 92, child: FoundPicture(url: api.mediaUrl(card.picture) ?? '')),
            Expanded(
              child: Padding(
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textDirection: textDirectionOf(title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700), height: 1.3),
                    ),
                    if (card.text.isNotEmpty)
                      Text(
                        card.text,
                        textDirection: textDirectionOf(card.text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                      ),
                    SizedBox(height: context.space(3)),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(AppIcons.externalLink, size: context.iconSize(12), color: scheme.onSurfaceVariant),
                        SizedBox(width: context.space(4)),
                        Flexible(
                          child: Text(
                            host,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The post, feed or list a post shows inside itself.
class _QuoteView extends StatelessWidget {
  const _QuoteView({required this.quote, required this.api, required this.onTap});
  final Found quote;
  final MessengerApi api;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final scheme = Theme.of(context).colorScheme;
    final body = q.message?.body.trim() ?? q.text;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: context.insets(const EdgeInsets.all(12)),
        decoration: _frame(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                RowAvatar(name: q.title, url: q.avatar.isEmpty ? null : api.mediaUrl(q.avatar), size: 22),
                SizedBox(width: context.space(8)),
                Flexible(
                  child: _NameLine(name: q.title, verified: q.verified, size: 13),
                ),
                if (q.message != null) ...[
                  SizedBox(width: context.space(8)),
                  Text(
                    foundWhen(context, q.message!.ts),
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
            if (body.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 6)),
                child: Text(
                  body,
                  textDirection: textDirectionOf(body),
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.label, height: 1.4),
                ),
              ),
            FoundPostMedia(post: q, api: api),
          ],
        ),
      ),
    );
  }
}
