import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/soft_card.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/media/open_media.dart';
import '../chat/message_text.dart';
import '../network_mark.dart';
import '../on_video.dart';
import '../platform_traits.dart';
import '../row_avatar.dart';
import 'found_actions.dart';
import 'found_bar.dart';
import 'found_sheets.dart';

/// Whether [f] is drawn the picture first ([PicturePost]) rather than as words with a picture.
bool isPicturePost(FoundAt f) =>
    f.hit.kind == FindKinds.posts && PlatformTraits.of(f.source.platform).picturesFirst && f.hit.medias.isNotEmpty;

/// A post whose picture says it: who posted it, the pictures from edge to edge, what the person can do with it, and the
/// words under it. The one card for every network whose posts are pictures ([PlatformTraits.picturesFirst]).
class PicturePost extends StatelessWidget {
  const PicturePost({
    super.key,
    required this.found,
    required this.actions,
    required this.onComments,
    this.onVideo,
    this.whole = false,
  });
  final FoundAt found;
  final FoundActions actions;

  /// Plays a video of it; without it, the file viewer does.
  final VoidCallback? onVideo;

  final VoidCallback onComments;

  /// The words are not cut short.
  final bool whole;

  MessengerApi get _api => actions.search.repo.api;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: actions.search.deeds,
    builder: (context, _) => SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(context),
          _LikedByTap(
            onLike: () {
              if (!found.hit.can.contains(FoundActs.like)) return false;
              if (!actions.search.deeds.did(found, FoundActs.like)) {
                unawaited(actions.act(context, found, FoundActs.like));
              }
              return true;
            },
            child: SensitiveCover(
              covered: found.hit.sensitive,
              child: PostPictures(medias: found.hit.medias, api: _api, onVideo: onVideo),
            ),
          ),
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(8, 4, 8, 0)),
            child: PicturePostBar(found: found, actions: actions, onComments: onComments),
          ),
          _words(context),
        ],
      ),
    ),
  );

  Widget _head(BuildContext context) {
    final h = found.hit;
    return Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: ValueKey('post-author-${h.id}'),
              onTap: h.author.isEmpty ? null : () => unawaited(actions.openAuthor(context, found)),
              customBorder: context.style.shapeOf(context.corners(AppShape.control)),
              child: Row(
                children: [
                  RowAvatar(
                    name: h.title,
                    url: h.avatar.isEmpty ? null : _api.mediaUrl(h.avatar),
                    network: found.source.platform,
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                h.title,
                                textDirection: textDirectionOf(h.title),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppRow.titleStyle(context),
                              ),
                            ),
                            if (h.verified) ...[
                              SizedBox(width: context.space(5)),
                              VerifiedMark(label: inlineText(context, 'Verified', 'تأیید شده')),
                            ],
                          ],
                        ),
                        Text(
                          [
                            // Where people go by their handle alone it says which network it is.
                            if (h.handle.isNotEmpty && h.handle != h.title)
                              isolated(atName(h.handle))
                            else
                              networkName(found.source.platform),
                            if (h.message case final m? when m.ts > 0) foundWhen(context, m.ts),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppRow.subtitleStyle(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (h.url.isNotEmpty) PostMenu(found: found, actions: actions),
        ],
      ),
    );
  }

  Widget _words(BuildContext context) {
    final body = found.hit.message?.body.trim() ?? '';
    if (body.isEmpty) return SizedBox(height: context.space(8));
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(14, 0, 14, 14)),
      child: PostWords(
        message: found.hit.message!,
        lines: whole ? null : 2,
        onLink: (url) => unawaited(actions.link(context, url)),
      ),
    );
  }
}

/// What a post offers besides the buttons: its address, and the network's own page.
class PostMenu extends StatelessWidget {
  const PostMenu({super.key, required this.found, required this.actions, this.color});
  final FoundAt found;
  final FoundActions actions;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final net = networkName(found.source.platform);
    return AppPopupMenuButton<String>(
      tooltip: context.l10n.more,
      icon: Icon(AppIcons.moreHorizontal, color: color),
      onSelected: (v) async {
        if (v == 'open') return actions.leave(context, found.hit.url);
        await Clipboard.setData(ClipboardData(text: found.hit.url));
        if (context.mounted) context.showMessage(inlineText(context, 'Link copied', 'پیوند کپی شد'));
      },
      itemBuilder: (_) => [
        menuItem('copy', AppIcons.copy, inlineText(context, 'Copy link', 'کپی پیوند')),
        menuItem('open', AppIcons.externalLink, inlineText(context, 'Open on $net', 'باز کردن در $net')),
      ],
    );
  }
}

/// Like and comments at the start, saving at the end.
class PicturePostBar extends StatelessWidget {
  const PicturePostBar({super.key, required this.found, required this.actions, required this.onComments});
  final FoundAt found;
  final FoundActions actions;
  final VoidCallback onComments;

  @override
  Widget build(BuildContext context) {
    final h = found.hit, deeds = actions.search.deeds;
    final liked = deeds.did(found, FoundActs.like);
    return Row(
      children: [
        FoundAct(
          key: ValueKey('found-like-${h.id}'),
          icon: liked ? AppIcons.heartFilled : AppIcons.heart,
          label: inlineText(context, 'Like', 'پسندیدن'),
          count: deeds.count(found, FoundActs.like),
          toggles: true,
          on: liked,
          color: Theme.of(context).colorScheme.error,
          onTap: () => unawaited(actions.act(context, found, FoundActs.like)),
        ),
        FoundAct(
          key: ValueKey('found-comments-${h.id}'),
          icon: AppIcons.chat,
          label: context.l10n.comments,
          count: deeds.count(found, FoundActs.reply),
          onTap: onComments,
        ),
        const Spacer(),
        if (h.can.contains(FoundActs.save)) SaveAct(found: found, actions: actions),
      ],
    );
  }
}

/// The words of a post, cut to [lines] until the person asks for the rest.
class PostWords extends StatefulWidget {
  const PostWords({super.key, required this.message, required this.onLink, this.lines, this.color});
  final BridgedMessage message;
  final void Function(String url) onLink;
  final int? lines;
  final Color? color;

  @override
  State<PostWords> createState() => _PostWordsState();
}

class _PostWordsState extends State<PostWords> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final body = widget.message.body.trim(), lines = widget.lines;
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontSize: context.text.body,
      height: 1.45,
      color: widget.color ?? context.palette.ink,
    );
    final whole = Directionality(
      textDirection: textDirectionOf(body),
      child: NetworkMessageText(
        body: body,
        html: widget.message.html,
        style: style,
        linkColor: widget.color ?? context.palette.accentText,
        onOpenLink: (u) => widget.onLink('$u'),
      ),
    );
    if (lines == null || _open) return whole;
    return LayoutBuilder(
      builder: (context, box) {
        final measured = TextPainter(
          text: TextSpan(text: body, style: style),
          textDirection: textDirectionOf(body),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: lines,
        )..layout(maxWidth: box.maxWidth);
        final cut = measured.didExceedMaxLines;
        measured.dispose();
        if (!cut) return whole;
        return Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    body,
                    textDirection: textDirectionOf(body),
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
                Text(
                  inlineText(context, 'More', 'بیشتر'),
                  style: AppRow.subtitleStyle(context).copyWith(color: widget.color?.withValues(alpha: .75)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The pictures and videos of a post, one at a time, side by side to swipe through. All have the shape of the first one,
/// within what still fits a screen beside its buttons.
class PostPictures extends StatefulWidget {
  const PostPictures({super.key, required this.medias, required this.api, this.onVideo});
  final List<BridgedMedia> medias;
  final MessengerApi api;
  final VoidCallback? onVideo;

  /// The tallest and the widest a post is shown.
  static const tall = 3 / 4, wide = 1.91;

  @override
  State<PostPictures> createState() => _PostPicturesState();
}

class _PostPicturesState extends State<PostPictures> {
  final _pages = PageController();
  int _at = 0;
  bool _over = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int by) => unawaited(
    _pages.animateToPage(
      _at + by,
      duration: context.motion(220) + const Duration(milliseconds: 1),
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final all = widget.medias;
    if (all.isEmpty) return const SizedBox.shrink();
    final shape = all.first.shape;
    final several = all.length > 1;
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final height = width / (shape <= 0 ? 1 : shape.clamp(PostPictures.tall, PostPictures.wide));
          return SizedBox(
            // A wide window keeps the words of the post in sight too.
            height: math.min(height, math.max(320, MediaQuery.sizeOf(context).height * .72)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pages,
                  itemCount: all.length,
                  onPageChanged: (i) => setState(() => _at = i),
                  itemBuilder: (context, i) => _one(context, all[i]),
                ),
                if (several) ...[
                  PositionedDirectional(
                    top: 10,
                    end: 10,
                    child: IgnorePointer(child: MediaTag(localDigits(context, '${_at + 1}/${all.length}'))),
                  ),
                  PositionedDirectional(
                    bottom: 10,
                    start: 0,
                    end: 0,
                    child: IgnorePointer(
                      child: _Dots(count: all.length, at: _at),
                    ),
                  ),
                  if (_over && _at > 0)
                    PositionedDirectional(start: 8, top: 0, bottom: 0, child: _Step(back: true, onTap: () => _go(-1))),
                  if (_over && _at < all.length - 1)
                    PositionedDirectional(end: 8, top: 0, bottom: 0, child: _Step(back: false, onTap: () => _go(1))),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _one(BuildContext context, BridgedMedia m) {
    final url = widget.api.mediaUrl(m.url) ?? '';
    void view() => unawaited(openMediaUrl(context, url: url, name: m.name, mime: m.mime, size: m.size));
    final still = m.isVideo ? m.thumb : m.url;
    return Semantics(
      image: !m.isVideo,
      button: true,
      label: m.isVideo ? inlineText(context, 'Play the video', 'پخش ویدیو') : m.name,
      child: GestureDetector(
        key: ValueKey('post-media-${m.url}'),
        onTap: m.isVideo ? widget.onVideo ?? view : view,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (still.isEmpty)
              const ColoredBox(color: Colors.black87)
            else
              FoundPicture(url: widget.api.mediaUrl(still) ?? '', cacheWidth: 1080),
            if (m.isVideo) const Center(child: PlayMark(size: 56)),
          ],
        ),
      ),
    );
  }
}

/// A short word over a picture's corner.
class MediaTag extends StatelessWidget {
  const MediaTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
    decoration: ShapeDecoration(color: Colors.black54, shape: context.style.shapeOf(context.corners(AppShape.control))),
    child: Text(
      text,
      style: TextStyle(color: Colors.white, fontSize: context.text.small, height: 1.55),
    ),
  );
}

/// Which of the pictures is shown. Of many, only those around it have a dot.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.at});
  final int count, at;

  @override
  Widget build(BuildContext context) {
    const most = 5;
    final from = (at - most ~/ 2).clamp(0, math.max(0, count - most));
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = from; i < math.min(count, from + most); i++)
          AnimatedContainer(
            duration: context.motion(160),
            margin: context.insets(const EdgeInsets.symmetric(horizontal: 2)),
            width: i == at ? 7 : 5,
            height: i == at ? 7 : 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: i == at ? 1 : .6),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3)],
            ),
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.back, required this.onTap});
  final bool back;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: OnVideoButton(
      icon: back ? AppIcons.chevronBack : AppIcons.chevronForward,
      label: back ? inlineText(context, 'Back', 'قبلی') : inlineText(context, 'Next', 'بعدی'),
      onTap: onTap,
    ),
  );
}

/// Two taps like what is under them, and a heart says so.
class _LikedByTap extends StatefulWidget {
  const _LikedByTap({required this.onLike, required this.child});

  /// Whether it can be liked at all.
  final bool Function() onLike;
  final Widget child;

  @override
  State<_LikedByTap> createState() => _LikedByTapState();
}

class _LikedByTapState extends State<_LikedByTap> {
  int _times = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTap: () {
      if (widget.onLike()) setState(() => _times++);
    },
    child: Stack(
      alignment: Alignment.center,
      children: [
        widget.child,
        if (_times > 0) IgnorePointer(child: LikeBurst(key: ValueKey(_times))),
      ],
    ),
  );
}

/// A heart that comes and goes once.
class LikeBurst extends StatelessWidget {
  const LikeBurst({super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(700),
    builder: (context, t, child) => Opacity(
      opacity: t >= 1 ? 0 : (t < .6 ? 1 : (1 - t) / .4),
      child: Transform.scale(scale: .6 + .5 * Curves.elasticOut.transform(t), child: child),
    ),
    child: Icon(
      AppIcons.heartFilled,
      size: context.iconSize(88),
      color: Colors.white,
      shadows: const [Shadow(color: Colors.black45, blurRadius: 18)],
    ),
  );
}
