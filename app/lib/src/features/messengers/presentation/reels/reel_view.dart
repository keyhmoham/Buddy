import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/media/clip_player.dart';
import '../found/found_actions.dart';
import '../found/found_comments.dart';
import '../found/found_sheets.dart';
import '../found/picture_post.dart';
import '../on_video.dart';
import '../row_avatar.dart';

/// One reel: the video, who made it and what they say at its foot, and what the person can do with it at its end.
///
/// A tap stops or goes on, two taps like it.
class ReelView extends ConsumerStatefulWidget {
  const ReelView({super.key, required this.found, required this.actions, required this.playing, this.wide = false});
  final FoundAt found;
  final FoundActions actions;

  /// It is the one on screen.
  final bool playing;

  /// The buttons stand beside the video instead of over it.
  final bool wide;

  /// The room for them there.
  static const side = 72.0;

  @override
  ConsumerState<ReelView> createState() => _ReelViewState();
}

class _ReelViewState extends ConsumerState<ReelView> {
  final _moved = ValueNotifier<double>(0);
  bool _stopped = false, _failed = false;
  int _hearts = 0;

  FoundAt get _f => widget.found;
  FoundActions get _does => widget.actions;
  MessengerApi get _api => _does.search.repo.api;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Nothing moves by itself for a person who asks for less movement.
    if (MediaQuery.disableAnimationsOf(context)) _stopped = true;
  }

  @override
  void didUpdateWidget(ReelView old) {
    super.didUpdateWidget(old);
    // One that was left stopped plays again when the person comes back to it.
    if (old.playing && !widget.playing && !MediaQuery.disableAnimationsOf(context)) _stopped = false;
  }

  @override
  void dispose() {
    _moved.dispose();
    super.dispose();
  }

  void _like() {
    if (!_f.hit.can.contains(FoundActs.like)) return;
    if (!_does.search.deeds.did(_f, FoundActs.like)) unawaited(_does.act(context, _f, FoundActs.like));
    setState(() => _hearts++);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _does.search.deeds,
    builder: (context, _) => widget.wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: ReelView.side),
              Expanded(
                child: CornerClip(corners: context.corners(AppShape.inner), child: _video(context)),
              ),
              SizedBox(width: ReelView.side, child: _buttons(context)),
            ],
          )
        : _video(context),
  );

  Widget _video(BuildContext context) {
    final m = _f.hit.medias.firstWhere((m) => m.isVideo, orElse: () => _f.hit.medias.first);
    final still = m.still.isEmpty ? null : _api.mediaUrl(m.still);
    // An upright video fills the page; any other shape is shown whole.
    final fit = m.shape > 0 && m.shape > .7 ? BoxFit.contain : BoxFit.cover;
    return LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            label: _stopped ? context.l10n.play : context.l10n.pause,
            child: GestureDetector(
              key: ValueKey('reel-tap-${_f.hit.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _stopped = !_stopped),
              onDoubleTap: _like,
              child: SensitiveCover(
                covered: _f.hit.sensitive,
                child: ColoredBox(
                  color: Colors.black,
                  child: ClipPlayer(
                    url: _api.mediaUrl(m.url) ?? '',
                    still: still == null
                        ? null
                        : FittedBox(
                            fit: fit,
                            clipBehavior: Clip.hardEdge,
                            child: SizedBox(
                              width: 90 * (m.shape <= 0 ? 1 : m.shape * 16 / 9),
                              height: 160,
                              child: FoundPicture(url: still, cacheWidth: 720),
                            ),
                          ),
                    playing: widget.playing && !_stopped,
                    muted: ref.watch(clipMutedProvider),
                    loop: true,
                    fit: fit,
                    onMoved: (at) => _moved.value = at,
                    onFailed: () => mounted ? setState(() => _failed = true) : null,
                  ),
                ),
              ),
            ),
          ),
          const IgnorePointer(child: _Shade()),
          if (_failed)
            Center(
              child: Text(
                context.l10n.thisVideoCannotBePlayedHere,
                style: TextStyle(color: Colors.white, fontSize: context.text.body),
              ),
            )
          else if (_stopped)
            const IgnorePointer(child: Center(child: PlayMark(size: 64))),
          if (_hearts > 0)
            IgnorePointer(
              child: Center(child: LikeBurst(key: ValueKey(_hearts))),
            ),
          PositionedDirectional(
            start: 0,
            end: widget.wide ? 0 : 64,
            bottom: 0,
            child: SafeArea(top: false, child: _words(context, box.maxHeight)),
          ),
          if (!widget.wide)
            PositionedDirectional(end: 4, bottom: 0, child: SafeArea(top: false, child: _buttons(context))),
          PositionedDirectional(start: 0, end: 0, bottom: 0, child: _line()),
        ],
      ),
    );
  }

  Widget _line() => ValueListenableBuilder(
    valueListenable: _moved,
    builder: (context, at, _) => Semantics(
      label: inlineText(context, 'How far the video is', 'پیشرفت ویدیو'),
      value: '${(at * 100).round()}%',
      child: OnVideoLine(at),
    ),
  );

  Widget _words(BuildContext context, double height) {
    final h = _f.hit;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(14, 0, 14, 16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: ValueKey('reel-author-${h.id}'),
            onTap: h.author.isEmpty ? null : () => unawaited(_does.openAuthor(context, _f)),
            customBorder: context.style.shapeOf(context.corners(AppShape.control)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RowAvatar(
                  name: h.title,
                  url: h.avatar.isEmpty ? null : _api.mediaUrl(h.avatar),
                  network: _f.source.platform,
                  size: 40,
                ),
                SizedBox(width: context.space(10)),
                Flexible(
                  child: Text(
                    h.title,
                    textDirection: textDirectionOf(h.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white, fontSize: context.text.body, fontWeight: context.weight(700)),
                  ),
                ),
                if (h.verified) ...[
                  SizedBox(width: context.space(5)),
                  Icon(
                    AppIcons.badgeCheck,
                    size: context.iconSize(16),
                    color: Colors.white,
                    semanticLabel: inlineText(context, 'Verified', 'تأیید شده'),
                  ),
                ],
              ],
            ),
          ),
          if (h.message case final m? when m.body.trim().isNotEmpty) ...[
            SizedBox(height: context.space(8)),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height * .4),
              child: SingleChildScrollView(
                child: PostWords(
                  message: m,
                  lines: 2,
                  color: Colors.white,
                  onLink: (url) => unawaited(_does.link(context, url)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final h = _f.hit, deeds = _does.search.deeds;
    final liked = deeds.did(_f, FoundActs.like), saved = deeds.did(_f, FoundActs.save);
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 16)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        spacing: context.space(8),
        children: [
          if (h.can.contains(FoundActs.like))
            OnVideoButton(
              key: ValueKey('found-like-${h.id}'),
              icon: liked ? AppIcons.heartFilled : AppIcons.heart,
              color: liked ? Theme.of(context).colorScheme.error : null,
              label: inlineText(context, 'Like', 'پسندیدن'),
              toggled: liked,
              count: deeds.count(_f, FoundActs.like),
              onTap: () => unawaited(_does.act(context, _f, FoundActs.like)),
            ),
          OnVideoButton(
            key: ValueKey('found-comments-${h.id}'),
            icon: AppIcons.chat,
            label: context.l10n.comments,
            count: deeds.count(_f, FoundActs.reply),
            onTap: () => unawaited(showPostTalk(context, _f, _does)),
          ),
          if (h.can.contains(FoundActs.save))
            OnVideoButton(
              key: ValueKey('found-save-${h.id}'),
              icon: saved ? AppIcons.bookmarkFilled : AppIcons.bookmark,
              label: inlineText(context, 'Save', 'ذخیره'),
              toggled: saved,
              onTap: () => unawaited(_does.act(context, _f, FoundActs.save)),
            ),
          if (h.url.isNotEmpty) PostMenu(found: _f, actions: _does, color: Colors.white),
        ],
      ),
    );
  }
}

/// Keeps white words readable on any picture, at the top and the foot of it.
class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black45, Colors.transparent, Colors.transparent, Colors.black87],
        stops: [0, .16, .55, 1],
      ),
    ),
  );
}
