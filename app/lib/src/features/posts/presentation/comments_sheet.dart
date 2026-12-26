import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/profile.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/avatar.dart';
import 'comment_states.dart';
import 'comment_tile.dart';
import 'post_actions.dart';
import 'share_post_parts.dart';
import '../../../design/theme/shapes.dart';

/// Opens the comments of [post]: a centered modal on wide screens and a
/// bottom sheet on phones. Readers like, reply to and report comments, their
/// authors delete them, and anyone signed in adds one from the composer at
/// the bottom. [onCount] hears how many comments the post has whenever that
/// changes.
Future<void> showCommentsSheet(
  BuildContext context,
  AppDependencies dependencies,
  FeedPost post, {
  ValueChanged<int>? onCount,
}) => showAdaptivePanel<void>(
  context,
  CommentsSheet(
    dependencies: dependencies,
    post: post,
    onCount: onCount,
    inBottomSheet: MediaQuery.sizeOf(context).width < Breakpoints.compact,
  ),
  breakpoint: 720,
  maxWidth: 600,
  maxHeight: 820,
  heightFactor: .92,
);

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    super.key,
    required this.dependencies,
    required this.post,
    this.onCount,
    this.inBottomSheet = false,
  });
  final AppDependencies dependencies;
  final FeedPost post;
  final ValueChanged<int>? onCount;

  /// Body stays clear; [showAppSheet] owns the frosted chrome.
  final bool inBottomSheet;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  List<SocialPost> _comments = const [];
  bool _loading = true;
  String? _error;
  bool _sending = false;

  /// Ids of comments whose like, or deletion, is on its way to the server.
  final _liking = <String>{};
  final _deleting = <String>{};

  /// The signed-in reader's profile, for their picture and name.
  UserProfile? _myProfile;

  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';
  String get _myHandle =>
      widget.dependencies.sessionController.session?.handle ?? '';
  String get _postId => widget.post.serverId ?? '';

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _load();
    _loadMe();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.dependencies.service.fetchComments(_postId);
      if (!mounted) return;
      setState(() {
        _comments = list;
        _loading = false;
      });
      widget.onCount?.call(list.length);
      unawaited(_resolveAuthors());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _loadMe() async {
    if (_me.isEmpty) return;
    try {
      final me = await widget.dependencies.service.fetchUserProfile(_me);
      if (!mounted) return;
      setState(() => _myProfile = me);
      unawaited(_resolveAuthors());
    } catch (_) {
      // The composer keeps the initials.
    }
  }

  /// Profiles fetched for comment authors the server sent without a name.
  final _authors = <String, Future<UserProfile?>>{};

  /// Fills in the name, handle and picture of every comment whose author
  /// came without them, fetching each author's profile once.
  Future<void> _resolveAuthors() async {
    final missing = {
      for (final c in _comments)
        if ((c.authorName.isEmpty && c.authorHandle.isEmpty) ||
            (c.authorAvatar.isEmpty && c.authorId == _me))
          c.authorId,
    }..remove('');
    if (missing.isEmpty) return;
    final service = widget.dependencies.service;
    final found = <String, UserProfile>{};
    await Future.wait([
      for (final id in missing)
        (_authors[id] ??= id == _me && _myProfile != null
                ? Future.value(_myProfile)
                : service
                      .fetchUserProfile(id)
                      .then<UserProfile?>((p) => p)
                      .catchError((_) => null))
            .then((p) {
              // A failed fetch is tried again the next time.
              if (p == null) _authors.remove(id);
              if (p != null) found[id] = p;
            }),
    ]);
    if (!mounted || found.isEmpty) return;
    setState(() {
      _comments = [
        for (final c in _comments)
          if (found[c.authorId] case final p?) _withAuthor(c, p) else c,
      ];
    });
  }

  static SocialPost _withAuthor(SocialPost c, UserProfile p) => c.copyWith(
    authorName: c.authorName.isNotEmpty ? c.authorName : p.name,
    authorHandle: c.authorHandle.isNotEmpty ? c.authorHandle : p.handle,
    authorAvatar: c.authorAvatar.isNotEmpty ? c.authorAvatar : p.avatar,
  );

  void _snack(String message) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(message)));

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
      final id = await widget.dependencies.service.commentPost(_postId, body);
      if (!mounted) return;
      _input.clear();
      setState(() {
        _sending = false;
        _comments = [
          ..._comments,
          SocialPost(
            id: id,
            authorId: _me,
            parentId: _postId,
            authorName: _myProfile?.name ?? _myHandle,
            authorHandle: _myProfile?.handle ?? _myHandle,
            authorAvatar: _myProfile?.avatar ?? '',
            body: body,
            createdAt: DateTime.now(),
          ),
        ];
      });
      widget.onCount?.call(_comments.length);
      _scrollToEnd();
      // Signs it with the reader's profile if that had not loaded yet.
      unawaited(_resolveAuthors());
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _snack(context.l10n.couldNotPostYourComment(e));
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

  void _replace(String id, SocialPost Function(SocialPost) change) =>
      setState(() {
        _comments = [for (final c in _comments) c.id == id ? change(c) : c];
      });

  Future<void> _toggleLike(SocialPost c) async {
    if (_liking.contains(c.id)) return;
    final liked = c.likedByMe;
    _liking.add(c.id);
    _replace(
      c.id,
      (p) => p.withLike(
        likes: liked ? (p.likes > 0 ? p.likes - 1 : 0) : p.likes + 1,
        likedByMe: !liked,
      ),
    );
    try {
      if (liked) {
        await widget.dependencies.service.unlikePost(c.id);
      } else {
        await widget.dependencies.service.likePost(c.id);
      }
    } catch (_) {
      if (mounted) _replace(c.id, (_) => c);
    } finally {
      _liking.remove(c.id);
    }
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
      await widget.dependencies.service.deletePost(c.id);
      if (!mounted) return;
      setState(() {
        _deleting.remove(c.id);
        _comments = _comments.where((p) => p.id != c.id).toList();
      });
      widget.onCount?.call(_comments.length);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting.remove(c.id));
      _snack(context.l10n.couldNotDeleteTheComment(e));
    }
  }

  Future<void> _report(SocialPost c) async {
    final report = await showReportPostDialog(context);
    if (report == null) return;
    try {
      await widget.dependencies.service.reportPost(
        c.id,
        reason: report.reason,
        note: report.note,
      );
      _snack(context.l10n.thanksTheAdminsWillReviewThis);
    } catch (e) {
      _snack(context.l10n.couldNotReportTheComment(e));
    }
  }

  Future<void> _copy(SocialPost c) async {
    await Clipboard.setData(ClipboardData(text: markupPlainText(c.body)));
    _snack(context.l10n.commentCopied);
  }

  bool get _loaded => !_loading && _error == null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Sheet / adaptive dialog host paints the glass; keep the body clear.
    final inSheet =
        widget.inBottomSheet || AppSheetScope.inSheetOf(context);
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          _header(scheme, inSheet: inSheet),
          Expanded(child: _body(scheme)),
          _composer(scheme),
        ],
      ),
    );
  }

  Widget _header(ColorScheme scheme, {required bool inSheet}) => Padding(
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
          child: _loaded
              ? Container(
                  key: ValueKey(_comments.length),
                  padding: context.insets(const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  )),
                  decoration: ShapeDecoration(
                    color: ThemeRoles.selectedFill(context),
                    shape: context.style.shapeOf(context.corners(99)),
                  ),
                  child: Text(
                    '${_comments.length}',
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

  Widget _body(ColorScheme scheme) {
    final preview = Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 8)),
      child: SharePostPreview(post: widget.post),
    );
    if (_loading) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          preview,
          for (var i = 0; i < 4; i++) CommentSkeleton(wide: i.isEven),
        ],
      );
    }
    if (_error != null) {
      return ListView(
        children: [
          preview,
          EmptyState(
            icon: AppIcons.cloudOff,
            title: context.l10n.commentsCouldNotBeLoaded,
            text: context.l10n.checkYourConnectionAndTryAgain,
            action: FilledButton.tonalIcon(
              onPressed: _load,
              icon: Icon(AppIcons.refreshCw, size: context.iconSize(18)),
              label: Text(context.l10n.retry),
            ),
          ),
        ],
      );
    }
    if (_comments.isEmpty) {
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
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        padding: context.insets(const EdgeInsets.only(bottom: 12)),
        itemCount: _comments.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) return preview;
          final c = _comments[i - 1];
          return CommentTile(
            key: ValueKey(c.id),
            comment: c,
            mine: _me.isNotEmpty && c.authorId == _me,
            byPostAuthor: c.authorId == widget.post.authorId,
            busy: _deleting.contains(c.id),
            headers: widget.dependencies.service.authHeaders(),
            resolveUrl: widget.dependencies.service.resolveContentUrl,
            onLike: () => _toggleLike(c),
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
                initialsOf(_myProfile?.name ?? _myHandle),
                color: ThemeRoles.identity(context, _me),
                radius: 18,
                avatar: _myProfile?.avatar,
                identity: _me,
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

