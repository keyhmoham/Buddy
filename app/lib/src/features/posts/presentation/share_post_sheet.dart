import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/halo_avatar.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/feed_post.dart';
import '../../../domain/models/space.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/avatar.dart';
import 'post_actions.dart';
import 'share_post_parts.dart';

/// Opens the share modal of [post]: the platform's share sheet, a copy of
/// its text, a repost to the user's public feed or the feed of a space they
/// are in, and a forward to any of their chats and project rooms. Shared
/// posts keep their original author. Returns how many places it was shared
/// to inside the app.
Future<int?> showSharePostSheet(
  BuildContext context,
  AppDependencies dependencies,
  FeedPost post,
) => showAdaptivePanel<int>(
  context,
  SharePostSheet(dependencies: dependencies, post: post),
  breakpoint: 720,
  maxWidth: 560,
  maxHeight: 760,
  heightFactor: .9,
);

class SharePostSheet extends StatefulWidget {
  const SharePostSheet({
    super.key,
    required this.dependencies,
    required this.post,
  });
  final AppDependencies dependencies;
  final FeedPost post;

  @override
  State<SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends State<SharePostSheet> {
  /// The public feed's key among the feed destinations.
  static const _publicFeed = '';

  List<Workspace> _spaces = const [];
  List<ChatSummary> _chats = const [];
  bool _loading = true;
  String? _loadError;
  final _feeds = <String>{};
  final _chatKeys = <String>{};
  final _query = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  FeedPost get post => widget.post;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = widget.dependencies.service;
    try {
      final results = await Future.wait([
        service.fetchSpaces(),
        service.fetchChats(),
      ]);
      if (!mounted) return;
      setState(() {
        // Direct chats are one-room spaces of their own; they are offered
        // as chats, not feeds.
        final directSpaces = {
          for (final c in results[1] as List<ChatSummary>)
            if (c.direct) c.spaceId,
        };
        _spaces = (results[0] as List<Workspace>)
            .where((s) => !directSpaces.contains(s.id))
            .toList();
        _chats = (results[1] as List<ChatSummary>)
            .where((c) => c.canSend)
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$e';
      });
    }
  }

  int get _selected => _feeds.length + _chatKeys.length;

  String get _q => _query.text.trim().toLowerCase();

  List<Workspace> get _visibleSpaces => _spaces
      .where((s) => _q.isEmpty || s.name.toLowerCase().contains(_q))
      .toList();

  List<ChatSummary> get _visibleChats => _chats
      .where(
        (c) =>
            _q.isEmpty ||
            '${c.title} ${c.spaceName} ${c.peer?.handle ?? ''}'
                .toLowerCase()
                .contains(_q),
      )
      .toList();

  /// The original of the post: the post itself, or the one it shares.
  String get _originalId =>
      post.isForward ? post.forwardOf : (post.serverId ?? '');

  String _chatBody() {
    final directive = forwardedPostMarkup(
      id: _originalId,
      authorId: post.isForward ? post.forwardAuthorId : post.authorId,
      name: post.isForward ? post.forwardName : post.name,
      handle: post.isForward
          ? post.forwardHandle
          : post.handle.replaceFirst('@', ''),
      avatar: post.isForward ? post.forwardAvatar : post.avatar,
      body: post.body,
    );
    final note = _message.text.trim();
    return note.isEmpty ? directive : '$note\n\n$directive';
  }

  Future<void> _share() async {
    final id = post.serverId;
    if (id == null || _selected == 0 || _sending) return;
    setState(() => _sending = true);
    final service = widget.dependencies.service;
    Future<bool> attempt(Future<Object?> Function() run) async {
      try {
        await run();
        return true;
      } catch (_) {
        return false;
      }
    }

    final body = _chatBody();
    final results = await Future.wait([
      for (final feed in _feeds)
        attempt(
          () => service.forwardPost(
            id,
            spaceId: feed == _publicFeed ? null : feed,
          ),
        ),
      for (final c in _chats.where((c) => _chatKeys.contains(c.key)))
        attempt(() => c.direct
            ? service.sendDirectMessage(
                c.peer?.id ?? c.roomId, body)
            : service.sendRoomMessage(c.spaceId, c.roomId, body)),
    ]);
    if (!mounted) return;
    final done = results.where((ok) => ok).length;
    final failed = results.length - done;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (failed == 0) {
      Navigator.pop(context, done);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(done == 1 ? context.l10n.shared : context.l10n.sharedToPlaces(done)),
        ),
      );
    } else {
      setState(() => _sending = false);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            done == 0
                ? context.l10n.couldNotShareThePost
                : context.l10n.sharedToFailed(done, failed),
          ),
        ),
      );
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: markupPlainText(post.body)));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(context.l10n.textCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chats = _visibleChats;
    final spaces = _visibleSpaces;
    final showPublic = _q.isEmpty || context.l10n.publicFeed.contains(_q);
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 14, 8, 4)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.sharePost,
                    style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 0)),
                  sliver: SliverList.list(
                    children: [
                      SharePostPreview(post: post),
                      SizedBox(height: context.space(14)),
                      Row(
                        children: [
                          Expanded(
                            child: Builder(
                              builder: (context) => QuickAction(
                                icon: AppIcons.share,
                                label: context.l10n.shareVia,
                                onTap: () => sharePostExternally(context, post),
                              ),
                            ),
                          ),
                          SizedBox(width: context.space(8)),
                          Expanded(
                            child: QuickAction(
                              icon: AppIcons.copy,
                              label: context.l10n.copyText,
                              onTap: _copy,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: context.space(16)),
                      TextField(
                        controller: _query,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(AppIcons.search),
                          hintText: context.l10n.searchSpacesAndChats,
                          suffixIcon: _query.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: context.l10n.clear,
                                  onPressed: () => setState(_query.clear),
                                  icon: Icon(
                                    AppIcons.close,
                                    size: context.iconSize(18),
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(height: context.space(16)),
                      ShareSectionLabel(context.l10n.repostToAFeed),
                      SizedBox(height: context.space(8)),
                    ],
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 12)),
                    child: _loading && _spaces.isEmpty
                        ? Skeleton(
                            child: Wrap(
                              spacing: context.space(8),
                              runSpacing: context.space(8),
                              children: [
                                for (var i = 0; i < 6; i++)
                                  SizedBox(
                                    width: 76,
                                    child: Column(
                                      children: [
                                        SizedBox(height: context.space(4)),
                                        const SkeletonCircle(size: 52),
                                        SizedBox(height: context.space(8)),
                                        const SkeletonLine(width: 48, height: 9),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          )
                        : Wrap(
                            spacing: context.space(8),
                            runSpacing: context.space(8),
                            children: [
                              if (showPublic)
                                FeedTarget(
                                  label: context.l10n.publicFeed2,
                                  selected: _feeds.contains(_publicFeed),
                                  onTap: () => setState(
                                    () => _toggle(_feeds, _publicFeed),
                                  ),
                                  child: Builder(builder: (context) {
                                    const radius = 26.0;
                                    final size = radius * 2;
                                    final corners =
                                        context.avatarBorderRadius(size);
                                    return HaloRing(
                                      borderRadius: corners,
                                      child: AvatarFace(
                                        size: size,
                                        borderRadius: corners,
                                        backgroundColor:
                                            ThemeRoles.wellFill(context),
                                        child: Icon(
                                          AppIcons.globe,
                                          color: ThemeRoles.wellInk(context),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              for (final s in spaces)
                                FeedTarget(
                                  label: s.name,
                                  selected: _feeds.contains(s.id),
                                  onTap: () =>
                                      setState(() => _toggle(_feeds, s.id)),
                                  child: Builder(builder: (context) {
                                    const size = 52.0;
                                    final corners =
                                        context.avatarBorderRadius(size);
                                    return HaloRing(
                                      accent: scheme.secondary,
                                      borderRadius: corners,
                                      child: AvatarPicture(
                                        avatar: s.avatar,
                                        size: size,
                                        borderRadius: corners,
                                        fallback: AvatarFace(
                                          size: size,
                                          borderRadius: corners,
                                          backgroundColor:
                                              ThemeRoles.wellFill(context),
                                          child: Text(
                                            s.name.isEmpty
                                                ? '#'
                                                : s.name.characters.first
                                                    .toUpperCase(),
                                            style: TextStyle(
                                              fontSize: context.text.heading,
                                              fontWeight: context.weight(700),
                                              color:
                                                  ThemeRoles.wellInk(context),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                            ],
                          ),
                  ),
                ),
                SliverPadding(
                  padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 8)),
                  sliver: SliverToBoxAdapter(
                    child: ShareSectionLabel(context.l10n.sendToAChat),
                  ),
                ),
                if (_loadError != null && _chats.isEmpty)
                  SliverToBoxAdapter(
                    child: Note(
                      icon: AppIcons.cloudOff,
                      text: context.l10n.yourChatsCouldNotBeLoaded,
                    ),
                  )
                else if (!_loading && chats.isEmpty)
                  SliverToBoxAdapter(
                    child: Note(
                      icon: AppIcons.messagesSquare,
                      text: _q.isEmpty
                          ? context.l10n.noChatsToSendToYet
                          : context.l10n.noChatMatches(_query.text.trim()),
                    ),
                  )
                else
                  SliverPadding(
                    padding: context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 12)),
                    sliver: SliverList.builder(
                      itemCount: chats.length,
                      itemBuilder: (context, i) {
                        final c = chats[i];
                        final on = _chatKeys.contains(c.key);
                        return ChatTarget(
                          chat: c,
                          selected: on,
                          userId: widget.dependencies.sessionController
                                  .session?.accountId ??
                              '',
                          onTap: () =>
                              setState(() => _toggle(_chatKeys, c.key)),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          _bottomBar(scheme),
        ],
      ),
    );
  }

  Widget _bottomBar(ColorScheme scheme) => AnimatedSize(
    duration: context.motion(180),
    alignment: Alignment.bottomCenter,
    child: Container(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 10, 16, 14)),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_chatKeys.isNotEmpty) ...[
            TextField(
              controller: _message,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(AppIcons.chat),
                hintText: context.l10n.addAMessageOptional,
              ),
            ),
            SizedBox(height: context.space(10)),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  _selected == 0
                      ? context.l10n.pickFeedsOrChatsToShare
                      : [
                          if (_feeds.isNotEmpty)
                            '${_feeds.length} feed${_feeds.length == 1 ? '' : 's'}',
                          if (_chatKeys.isNotEmpty)
                            '${_chatKeys.length} chat${_chatKeys.length == 1 ? '' : 's'}',
                        ].join(' · '),
                  style: TextStyle(
                    fontSize: context.text.label,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _selected == 0 || _sending ? null : _share,
                icon: _sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(AppIcons.send, size: context.iconSize(18)),
                label: Text(_selected <= 1 ? context.l10n.share : context.l10n.shareTo(_selected)),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  static void _toggle(Set<String> set, String key) {
    if (!set.remove(key)) set.add(key);
  }
}

