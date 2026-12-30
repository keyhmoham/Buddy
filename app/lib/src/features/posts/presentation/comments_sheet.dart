import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/report_form.dart';
import 'comment_states.dart';
import 'comment_tile.dart';
import 'comments.dart';
import 'share_post_parts.dart';

/// Opens the comments of [post]: a centered modal on wide screens and a
/// bottom sheet on phones. Readers like, reply to and report comments, their
/// authors delete them, and anyone signed in adds one from the composer at
/// the bottom. [onCount] hears how many comments the post has whenever that
/// changes.
Future<void> showCommentsSheet(BuildContext context, FeedPost post, {ValueChanged<int>? onCount}) =>
    showAdaptivePanel<void>(
      context,
      CommentsSheet(
        post: post,
        onCount: onCount,
        inBottomSheet: MediaQuery.sizeOf(context).width < Breakpoints.compact,
      ),
      breakpoint: 720,
      maxWidth: 600,
      maxHeight: 820,
      heightFactor: .92,
    );

class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({super.key, required this.post, this.onCount, this.inBottomSheet = false});
  final FeedPost post;
  final ValueChanged<int>? onCount;

  /// Body stays clear; [showAppSheet] owns the frosted chrome.
  final bool inBottomSheet;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  bool _sending = false;

  /// Ids of comments whose deletion is on its way to the node.
  final _deleting = <String>{};

  String get _me => ref.read(accountIdProvider);
  String get _postId => widget.post.serverId ?? '';
  Comments get _does => ref.read(commentsProvider(_postId).notifier);

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      ref.invalidate(commentsProvider(_postId));
      await ref.read(commentsProvider(_postId).future);
    } catch (_) {
      // The page says it.
    }
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(_scroll.position.maxScrollExtent, duration: context.motion(280), curve: Curves.easeOutCubic);
  });

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending || _postId.isEmpty) return;
    setState(() => _sending = true);
    try {
      await _does.add(body);
      if (!mounted) return;
      _input.clear();
      _scrollToEnd();
    } catch (e) {
      say(appL10n.couldNotPostYourComment(errorText(e)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _replyTo(SocialPost c) {
    if (c.authorHandle.isEmpty) {
      _focus.requestFocus();
      return;
    }
    final mention = '@${c.authorHandle} ';
    if (!_input.text.startsWith(mention)) {
      _input.value = TextEditingValue(
        text: '$mention${_input.text}',
        selection: TextSelection.collapsed(offset: mention.length + _input.text.length),
      );
    }
    _focus.requestFocus();
  }

  Future<void> _delete(SocialPost c) async {
    final ok = await askFirst(
      context,
      title: context.l10n.deleteThisComment,
      text: context.l10n.itIsRemovedForEveryone,
      action: context.l10n.delete2,
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting.add(c.id));
    try {
      await _does.delete(c);
    } catch (e) {
      say(appL10n.couldNotDeleteTheComment(errorText(e)));
    } finally {
      if (mounted) setState(() => _deleting.remove(c.id));
    }
  }

  Future<void> _report(SocialPost c) async {
    final report = await askPostReport(context);
    if (report == null) return;
    try {
      await _does.report(c, reason: report.reason, note: report.note);
      say(appL10n.thanksTheAdminsWillReviewThis);
    } catch (e) {
      say(appL10n.couldNotReportTheComment(errorText(e)));
    }
  }

  Future<void> _copy(SocialPost c) async {
    await Clipboard.setData(ClipboardData(text: markupPlainText(c.body)));
    say(appL10n.commentCopied);
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(commentsProvider(_postId));
    ref.listen(commentsProvider(_postId), (before, now) {
      final count = now.value?.length;
      if (count != null && count != before?.value?.length) {
        widget.onCount?.call(count);
      }
    });
    // Sheet / adaptive dialog host paints the glass; keep the body clear.
    final inSheet = widget.inBottomSheet || AppSheetScope.inSheetOf(context);
    final header = _header(read.value?.length, inSheet: inSheet);
    // In a bottom sheet the title scrolls away with the comments.
    final scrolls = AppSheetScope.inBottomSheetOf(context);
    return Material(
      color: Colors.transparent,
      child: ScrollEdges(
        top: scrolls ? null : header,
        bottom: _composer(),
        child: _body(read, top: scrolls ? header : null),
      ),
    );
  }

  Widget _header(int? count, {required bool inSheet}) => Padding(
    // A sheet already has its handle above.
    padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(20, inSheet ? 4 : 12, 16, 0)),
    child: PanelHeader(
      title: count == null || count == 0
          ? context.l10n.comments
          : '${context.l10n.comments} · ${localDigits(context, '$count')}',
      onClose: () => Navigator.maybePop(context),
    ),
  );

  /// The post and its comments, under [top] when that scrolls with them.
  Widget _body(AsyncValue<List<SocialPost>> read, {Widget? top}) {
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?top,
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 8)),
          child: SharePostPreview(post: widget.post),
        ),
      ],
    );
    final comments = read.value;
    if (comments == null && read.isLoading) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          preview,
          for (var i = 0; i < 4; i++) CommentSkeleton(wide: i.isEven),
        ],
      );
    }
    if (comments == null) {
      return ListView(
        children: [
          preview,
          EmptyState(
            icon: AppIcons.cloudOff,
            title: context.l10n.commentsCouldNotBeLoaded,
            text: context.l10n.checkYourConnectionAndTryAgain,
            action: FilledButton.tonalIcon(
              onPressed: _refresh,
              icon: Icon(AppIcons.refreshCw, size: context.iconSize(18)),
              label: Text(context.l10n.retry),
            ),
          ),
        ],
      );
    }
    if (comments.isEmpty) {
      return ListView(
        children: [
          preview,
          EmptyState(
            icon: AppIcons.messagesSquare,
            title: context.l10n.noCommentsYet,
            text: context.l10n.startTheConversationBeTheFirst,
            action: TextButton(onPressed: _focus.requestFocus, child: Text(context.l10n.writeAComment)),
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scroll,
        padding: context.insets(const EdgeInsets.only(bottom: 12)),
        itemCount: comments.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) return preview;
          final c = comments[i - 1];
          return CommentTile(
            key: ValueKey(c.id),
            comment: c,
            mine: _me.isNotEmpty && c.authorId == _me,
            byPostAuthor: c.authorId == widget.post.authorId,
            busy: _deleting.contains(c.id),
            headers: ref.read(tootiServiceProvider).authHeaders(),
            resolveUrl: ref.read(tootiServiceProvider).resolveContentUrl,
            onLike: () => _does.toggleLike(c),
            onReply: () => _replyTo(c),
            onCopy: () => _copy(c),
            onDelete: () => _delete(c),
            onReport: () => _report(c),
          );
        },
      ),
    );
  }

  Widget _composer() {
    final canSend = _input.text.trim().isNotEmpty && !_sending;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 12)),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 4)),
              child: AppAvatar(
                ref.watch(accountProvider(_me)).value?.name ?? ref.watch(sessionProvider).session?.handle ?? '',
                size: 36,
                avatar: ref.watch(sessionProvider).avatar,
                identity: HaloRingCache.person(_me),
              ),
            ),
            SizedBox(width: context.space(10)),
            Expanded(
              child: AppTextField(
                controller: _input,
                focusNode: _focus,
                enabled: _me.isNotEmpty && _postId.isNotEmpty,
                maxLines: 5,
                capitals: TextCapitalization.sentences,
                action: TextInputAction.send,
                onSubmitted: (_) => _send(),
                hint: _me.isEmpty ? context.l10n.signInToComment : context.l10n.addAComment,
              ),
            ),
            SizedBox(width: context.space(8)),
            AnimatedScale(
              duration: context.motion(160),
              scale: canSend || _sending ? 1 : .9,
              child: IconButton.filled(
                tooltip: context.l10n.postComment,
                onPressed: canSend ? _send : null,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(AppIcons.arrowUp),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
