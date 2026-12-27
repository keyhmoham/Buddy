import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/avatar.dart';
import 'comment_states.dart';
import 'comment_tile.dart';
import 'comments.dart';
import 'post_actions.dart';
import 'share_post_parts.dart';

/// Opens the comments of [post]: a centered modal on wide screens and a
/// bottom sheet on phones. Readers like, reply to and report comments, their
/// authors delete them, and anyone signed in adds one from the composer at
/// the bottom. [onCount] hears how many comments the post has whenever that
/// changes.
Future<void> showCommentsSheet(
  BuildContext context,
  FeedPost post, {
  ValueChanged<int>? onCount,
}) => showAdaptivePanel<void>(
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
  const CommentsSheet({
    super.key,
    required this.post,
    this.onCount,
    this.inBottomSheet = false,
  });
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
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: context.motion(280),
      curve: Curves.easeOutCubic,
    );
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
      say(appL10n.couldNotPostYourComment(e));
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
        selection: TextSelection.collapsed(
          offset: mention.length + _input.text.length,
        ),
      );
    }
    _focus.requestFocus();
  }

  Future<void> _delete(SocialPost c) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.trash2),
        title: Text(context.l10n.deleteThisComment),
        content: Text(context.l10n.itIsRemovedForEveryone),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete2),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting.add(c.id));
    try {
      await _does.delete(c);
    } catch (e) {
      say(appL10n.couldNotDeleteTheComment(e));
    } finally {
      if (mounted) setState(() => _deleting.remove(c.id));
    }
  }

  Future<void> _report(SocialPost c) async {
    final report = await showReportPostDialog(context);
    if (report == null) return;
    try {
      await _does.report(c, reason: report.reason, note: report.note);
      say(appL10n.thanksTheAdminsWillReviewThis);
    } catch (e) {
      say(appL10n.couldNotReportTheComment(e));
    }
  }

  Future<void> _copy(SocialPost c) async {
    await Clipboard.setData(ClipboardData(text: markupPlainText(c.body)));
    say(appL10n.commentCopied);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final read = ref.watch(commentsProvider(_postId));
    ref.listen(commentsProvider(_postId), (before, now) {
      final count = now.value?.length;
      if (count != null && count != before?.value?.length) {
        widget.onCount?.call(count);
      }
    });
    // Sheet / adaptive dialog host paints the glass; keep the body clear.
    final inSheet =
        widget.inBottomSheet || AppSheetScope.inSheetOf(context);
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          _header(scheme, read.value?.length, inSheet: inSheet),
          Expanded(child: _body(read)),
          _composer(scheme),
        ],
      ),
    );
  }

  Widget _header(ColorScheme scheme, int? count, {required bool inSheet}) => Padding(
    // Sheet chrome already has a drag handle; tighten the title inset.
    padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(20, inSheet ? 4 : 12, 8, 4)),
    child: Row(
      children: [
        Text(
          context.l10n.comments,
          style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
        ),
        SizedBox(width: context.space(8)),
        AnimatedSwitcher(
          duration: context.motion(180),
          child: count != null
              ? Container(
                  key: ValueKey(count),
                  padding: context.insets(const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  )),
                  decoration: ShapeDecoration(
                    color: ThemeRoles.selectedFill(context),
                    shape: context.style.shapeOf(context.corners(99)),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.primary,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const Spacer(),
        IconButton(
          tooltip: context.l10n.close,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close),
        ),
      ],
    ),
  );

  Widget _body(AsyncValue<List<SocialPost>> read) {
    final preview = Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 8)),
      child: SharePostPreview(post: widget.post),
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
            action: TextButton(
              onPressed: _focus.requestFocus,
              child: Text(context.l10n.writeAComment),
            ),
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
            headers: ref.read(buddyServiceProvider).authHeaders(),
            resolveUrl: ref.read(buddyServiceProvider).resolveContentUrl,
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

  Widget _composer(ColorScheme scheme) {
    // A bottom sheet stays above the keyboard itself; a dialog already does.
    final inSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final keyboard = inSheet ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final canSend = _input.text.trim().isNotEmpty && !_sending;
    return Container(
      padding: EdgeInsets.fromLTRB(context.space(12), context.space(10), context.space(12), context.space(12) + keyboard),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 4)),
              child: AppAvatar(
                ref.watch(accountProvider(_me)).value?.name ??
                    ref.watch(sessionProvider).session?.handle ??
                    '',
                size: 36,
                avatar: ref.watch(sessionProvider).avatar,
                identity: HaloRingCache.person(_me),
              ),
            ),
            SizedBox(width: context.space(10)),
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _focus,
                enabled: _me.isNotEmpty && _postId.isNotEmpty,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _me.isEmpty
                      ? context.l10n.signInToComment
                      : context.l10n.addAComment,
                  filled: true,
                  fillColor: context.surfaceColor(SurfaceRole.inset),
                  contentPadding: context.insets(const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  )),
                  border: OutlineInputBorder(
                    borderRadius: context.corners(28),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: context.corners(28),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: context.corners(28),
                    borderSide: BorderSide(color: scheme.primary, width: 1.4),
                  ),
                ),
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
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(AppIcons.arrowUp),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

