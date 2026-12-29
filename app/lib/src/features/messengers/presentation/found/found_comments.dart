import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/layout/app_layout.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/near_end.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../data/found_comments.dart';
import '../chat/message_text.dart';
import '../network_mark.dart';
import '../row_avatar.dart';
import 'found_actions.dart';
import 'found_bar.dart';
import 'found_sheets.dart';
import 'picture_post.dart';

/// Opens the comments of a post over what is on screen.
Future<void> showPostTalk(BuildContext context, FoundAt post, FoundActions actions) => showAdaptivePanel<void>(
  context,
  PostTalkView(post: post, actions: actions),
  breakpoint: 720,
  maxWidth: 600,
  heightFactor: .92,
);

/// A post whose picture says it on a page of its own, with everything said under it.
class PicturePostPage extends StatelessWidget {
  const PicturePostPage({super.key, required this.found, required this.actions, this.onVideo});
  final FoundAt found;
  final FoundActions actions;

  /// Plays the video of the post, as it was read.
  final void Function(BuildContext context, FoundAt post)? onVideo;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PageAppBar(title: Text(inlineText(context, 'Post', 'پست'))),
    body: SafeArea(
      top: false,
      child: PostTalkView(post: found, actions: actions, whole: true, onVideo: onVideo),
    ),
  );
}

/// The comments of a post and the field to write one: in a sheet, or with [whole] under the post itself.
class PostTalkView extends ConsumerStatefulWidget {
  const PostTalkView({super.key, required this.post, required this.actions, this.whole = false, this.onVideo});
  final FoundAt post;
  final FoundActions actions;
  final bool whole;
  final void Function(BuildContext context, FoundAt post)? onVideo;

  @override
  ConsumerState<PostTalkView> createState() => _PostTalkViewState();
}

class _PostTalkViewState extends ConsumerState<PostTalkView> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _talk = postTalkProvider((finder: widget.actions.search.finder, found: widget.post, whole: widget.whole));

  /// The comment that is answered; null for the post itself.
  Found? _to;
  bool _sending = false;

  PostTalkReader get _reads => ref.read(_talk.notifier);
  FindSource get _source => widget.post.source;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim(), to = _to;
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _reads.write(text, to: to);
      widget.actions.search.deeds.replied(widget.post);
      if (!mounted) return;
      _text.clear();
      setState(() => _to = null);
    } catch (e) {
      if (mounted) context.showMessage(errorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _answer(Found c) {
    setState(() => _to = c);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final talk = ref.watch(_talk);
    final now = FoundAt(_source, talk.post ?? widget.post.hit);
    final can = now.hit.can.contains(FoundActs.reply);
    final scrolls = AppSheetScope.inBottomSheetOf(context);
    final title = Padding(
      padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(20, scrolls ? 4 : 12, 16, 8)),
      child: PanelHeader(title: context.l10n.comments, onClose: () => Navigator.maybePop(context)),
    );
    return ListenableBuilder(
      listenable: widget.actions.search.deeds,
      builder: (context, _) => Material(
        color: Colors.transparent,
        child: LayoutBuilder(
          builder: (context, box) {
            // The column of the room there is, which on a wide window may be a panel beside a chat.
            final side = widget.whole ? AppLayout.columnMargin(context, box.maxWidth) : 0.0;
            return Column(
              children: [
                if (!widget.whole && !scrolls) title,
                Expanded(
                  child: NearEnd(
                    onNear: () {
                      if (talk.asked && talk.next.isNotEmpty && talk.error.isEmpty) unawaited(_reads.more());
                    },
                    child: _list(
                      context,
                      talk,
                      now,
                      side: widget.whole ? side : 8,
                      top: !widget.whole && scrolls ? title : null,
                    ),
                  ),
                ),
                if (can)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: math.max(0, side - context.space(16))),
                    child: _composer(context),
                  )
                else if (talk.asked || !widget.whole)
                  _closed(context),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _list(BuildContext context, PostTalk talk, FoundAt now, {required double side, Widget? top}) {
    final shown = [
      for (final h in talk.hits)
        if (!widget.actions.search.deeds.gone(FoundAt(_source, h))) h,
    ];
    return CustomScrollView(
      slivers: [
        if (top != null) SliverToBoxAdapter(child: top),
        if (widget.whole)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, context.space(4), side, context.space(8)),
            sliver: SliverToBoxAdapter(
              child: now.hit.medias.isEmpty && !talk.asked && talk.error.isEmpty
                  ? const SkeletonCard(mediaHeight: 320)
                  : now.hit.medias.isEmpty
                  ? const SizedBox.shrink()
                  : PicturePost(
                      found: now,
                      actions: widget.actions,
                      whole: true,
                      onComments: _focus.requestFocus,
                      onVideo: widget.onVideo == null ? null : () => widget.onVideo!(context, now),
                    ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) => TalkLine(
              key: ValueKey('talk-${shown[i].id}'),
              comment: FoundAt(_source, shown[i]),
              actions: widget.actions,
              answers: talk.under[shown[i].id],
              onAnswer: shown[i].can.contains(FoundActs.reply) ? () => _answer(shown[i]) : null,
              onAnswers: () => unawaited(_reads.open(shown[i])),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 0, side, context.space(16)),
          sliver: SliverToBoxAdapter(child: _foot(context, talk, empty: shown.isEmpty)),
        ),
      ],
    );
  }

  Widget _foot(BuildContext context, PostTalk talk, {required bool empty}) {
    if (talk.loading) {
      return SkeletonList(itemCount: empty ? 4 : 1, padding: EdgeInsets.zero);
    }
    if (talk.error.isNotEmpty) {
      return NothingHere(
        icon: AppIcons.cloudOff,
        title: errorText(talk.error),
        below: Center(
          child: RowButton(label: context.l10n.tryAgain, onPressed: () => unawaited(_reads.more())),
        ),
      );
    }
    return empty ? NothingHere(icon: AppIcons.chat, title: context.l10n.noCommentsYet) : const SizedBox.shrink();
  }

  Widget _closed(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.all(16)),
    child: Text(
      inlineText(context, 'Comments are closed for this post.', 'نظر دادن برای این پست بسته است.'),
      textAlign: TextAlign.center,
      style: AppRow.subtitleStyle(context),
    ),
  );

  Widget _composer(BuildContext context) {
    final to = _to, net = networkName(_source.platform);
    final ready = _text.text.trim().isNotEmpty && !_sending;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 12)),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (to != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      inlineText(context, 'Answering ${isolated(to.title)}', 'پاسخ به ${isolated(to.title)}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppRow.subtitleStyle(context),
                    ),
                  ),
                  RoundAction(
                    icon: AppIcons.close,
                    iconSize: 18,
                    tooltip: context.l10n.cancel,
                    onPressed: () => setState(() => _to = null),
                  ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AppTextField(
                    key: const ValueKey('talk-text'),
                    controller: _text,
                    focusNode: _focus,
                    maxLines: 5,
                    capitals: TextCapitalization.sentences,
                    hint: inlineText(context, 'Comment on $net', 'نظر در $net'),
                  ),
                ),
                SizedBox(width: context.space(8)),
                IconButton.filled(
                  key: const ValueKey('talk-send'),
                  tooltip: context.l10n.postComment,
                  onPressed: ready ? _send : null,
                  icon: _sending
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(AppIcons.arrowUp),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One comment: who, what, and quietly under it when, answering and how many answers there are. The like stands at the end.
class TalkLine extends StatelessWidget {
  const TalkLine({
    super.key,
    required this.comment,
    required this.actions,
    required this.onAnswers,
    this.onAnswer,
    this.answers,
  });
  final FoundAt comment;
  final FoundActions actions;
  final VoidCallback? onAnswer;
  final VoidCallback onAnswers;

  /// How far its answers were read; null when they were not asked for.
  final ({String next, bool loading})? answers;

  @override
  Widget build(BuildContext context) {
    final h = comment.hit, m = h.message, deeds = actions.search.deeds;
    final api = actions.search.repo.api;
    final quiet = AppRow.subtitleStyle(context);
    final liked = deeds.did(comment, FoundActs.like);
    final author = h.author.isEmpty ? null : () => unawaited(actions.openAuthor(context, comment));
    Widget link(String key, String label, VoidCallback onTap) => Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('$key-${h.id}'),
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
          child: Text(label, style: quiet.copyWith(fontWeight: context.weight(600))),
        ),
      ),
    );
    final more = h.replies > 0 && (answers == null || answers!.next.isNotEmpty);
    return Padding(
      padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(8.0 + 36 * h.depth.clamp(0, 2), 6, 0, 0)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: author,
            customBorder: const CircleBorder(),
            child: RowAvatar(
              name: h.title,
              url: h.avatar.isEmpty ? null : api.mediaUrl(h.avatar),
              size: h.depth > 0 ? 28 : 36,
            ),
          ),
          SizedBox(width: context.space(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: author,
                  child: Text(
                    h.title,
                    textDirection: textDirectionOf(h.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                  ),
                ),
                if (m != null && m.body.isNotEmpty)
                  Directionality(
                    textDirection: textDirectionOf(m.body),
                    child: NetworkMessageText(
                      body: m.body,
                      html: m.html,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium!.copyWith(fontSize: context.text.body, height: 1.45),
                      linkColor: context.palette.accentText,
                      onOpenLink: (u) => unawaited(actions.link(context, '$u')),
                    ),
                  ),
                if (m?.media case final media?)
                  Padding(
                    padding: context.insets(const EdgeInsets.only(top: 4)),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: 140,
                        height: 140 / (media.shape <= 0 ? 1 : media.shape.clamp(.6, 2)),
                        child: FoundPicture(url: api.mediaUrl(media.url) ?? ''),
                      ),
                    ),
                  ),
                Wrap(
                  spacing: context.space(16),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (m != null && m.ts > 0) Text(foundWhen(context, m.ts), style: quiet),
                    if (onAnswer != null) link('talk-answer', inlineText(context, 'Reply', 'پاسخ'), onAnswer!),
                    if (h.can.contains(FoundActs.delete))
                      link(
                        'talk-delete',
                        inlineText(context, 'Delete', 'حذف'),
                        () => unawaited(actions.act(context, comment, FoundActs.delete)),
                      ),
                    if (answers?.loading ?? false)
                      const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    else if (more)
                      link(
                        'talk-answers',
                        answers == null
                            ? inlineText(
                                context,
                                h.replies == 1 ? 'Show 1 reply' : 'Show ${shortCount(context, h.replies)} replies',
                                'نمایش ${shortCount(context, h.replies)} پاسخ',
                              )
                            : inlineText(context, 'More replies', 'پاسخ‌های بیشتر'),
                        onAnswers,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (h.can.contains(FoundActs.like))
            FoundAct(
              key: ValueKey('found-like-${h.id}'),
              icon: liked ? AppIcons.heartFilled : AppIcons.heart,
              label: inlineText(context, 'Like', 'پسندیدن'),
              count: deeds.count(comment, FoundActs.like),
              countBelow: true,
              toggles: true,
              on: liked,
              color: Theme.of(context).colorScheme.error,
              onTap: () => unawaited(actions.act(context, comment, FoundActs.like)),
            )
          else
            SizedBox(width: context.space(8)),
        ],
      ),
    );
  }
}
