import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/media/open_media.dart';
import '../../data/found_reads.dart';
import '../network_mark.dart';
import '../platform_traits.dart';
import '../profile/found_profile.dart';
import 'found_actions.dart';
import 'found_bar.dart';
import 'found_comments.dart';
import 'found_deeds.dart';
import 'found_list.dart';
import 'found_post.dart';
import 'found_sheets.dart';

/// The page of [found], whatever it is: of a person, of a post, or of
/// something with a list of its own. [tab] is the one of its list.
Widget foundPage(FoundAt found, FoundActions actions, {String tab = '', ValueChanged<String>? onTab}) =>
    switch (found.hit) {
      Found(kind: FindKinds.people) => FoundProfilePage(found: found, actions: actions, tab: tab, onTab: onTab),
      // A link to a post does not say what is in it: the network does.
      Found(kind: FindKinds.posts) when PlatformTraits.of(found.source.platform).picturesFirst => PicturePostPage(
        found: found,
        actions: actions,
        onVideo: (context, post) => unawaited(actions.openReels(context, start: post)),
      ),
      _ => FoundPageScreen(found: found, actions: actions, tab: tab, onTab: onTab),
    };

/// What a network shows of a post with its answers, a feed, a list, a server or an app, drawn by Tooti. Everything
/// tapped on it opens another such page; the network itself is only a button in the bar.
class FoundPageScreen extends ConsumerStatefulWidget {
  const FoundPageScreen({super.key, required this.found, required this.actions, this.tab = '', this.onTab});

  /// What was tapped: shown at once, while the rest is asked for.
  final FoundAt found;
  final FoundActions actions;

  /// The tab it opens on; its first for ''.
  final String tab;

  /// The person went to another tab; '' for the first.
  final ValueChanged<String>? onTab;

  @override
  ConsumerState<FoundPageScreen> createState() => _FoundPageScreenState();
}

class _FoundPageScreenState extends ConsumerState<FoundPageScreen> {
  final _scroll = ScrollController();
  final _mainKey = GlobalKey();

  late final _reads = foundPageProvider((finder: widget.actions.search.finder, found: widget.found));

  /// What was read so far.
  FoundPageState get _now => ref.read(_reads);
  FoundPage? get _page => _now.page;

  FindSource get _source => widget.found.source;
  MessengerApi get _api => widget.actions.search.repo.api;

  /// The page's own words about it, else what the answer that led here said.
  Found get _about => _page?.about ?? widget.found.hit;
  bool get _isPost => _about.message != null;
  bool get _known => widget.found.hit.title.isNotEmpty;

  FoundDeeds get _deeds => widget.actions.search.deeds;

  void _done() {
    if (!mounted) return;
    if (_isPost && _deeds.gone(FoundAt(_source, _about))) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {});
    }
  }

  Widget _bar(Found f) => FoundPostBar(
    found: FoundAt(_source, f),
    actions: widget.actions,
    onReplied: (mine) {
      if (_isPost && mounted) ref.read(_reads.notifier).replied(f, mine);
    },
  );

  @override
  void initState() {
    super.initState();
    _deeds.addListener(_done);
    _scroll.addListener(_near);
    ref.read(_reads.notifier).start(widget.tab);
    ref.listenManual(_reads, (before, now) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // A reply opens at itself; what it answers is above it.
        final c = _mainKey.currentContext;
        if (before?.page == null && (now.page?.above.isNotEmpty ?? false) && c != null && c.mounted) {
          unawaited(Scrollable.ensureVisible(c));
        }
        _near();
      });
    });
  }

  @override
  void dispose() {
    _deeds.removeListener(_done);
    _scroll.dispose();
    super.dispose();
  }

  void _near() {
    if (!_scroll.hasClients || _scroll.position.extentAfter > 700) return;
    final l = _now.list;
    if (l.asked && l.next.isNotEmpty && l.error.isEmpty) unawaited(ref.read(_reads.notifier).more());
  }

  Future<void> _open(Found f) => widget.actions.open(context, FoundAt(_source, f));
  void _link(String url) => unawaited(widget.actions.link(context, url));

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(_reads).tab;
    final wide = (MediaQuery.sizeOf(context).width - 680) / 2;
    final pad = wide > 12 ? wide : 12.0;
    final url = _about.url.isNotEmpty ? _about.url : widget.found.hit.url;
    final net = networkName(_source.platform);
    return Scaffold(
      appBar: PageAppBar(
        title: Text(_title(context)),
        actions: [
          if (url.isNotEmpty)
            Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 8)),
              child: IconButton(
                tooltip: inlineText(context, 'Open on $net', 'باز کردن در $net'),
                onPressed: () => unawaited(widget.actions.leave(context, url)),
                icon: Icon(AppIcons.externalLink, size: context.iconSize(21)),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, context.space(4), pad, 0),
              sliver: SliverToBoxAdapter(child: _head(context)),
            ),
            if (_page case final FoundPage p when p.tabs.length > 1)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, context.space(14), pad, 0),
                sliver: SliverToBoxAdapter(
                  child: SegmentedTabBar(
                    key: const ValueKey('found-page-tabs'),
                    labels: [for (final t in p.tabs) foundTabLabel(context, t)],
                    selectedIndex: p.tabs.indexOf(tab).clamp(0, p.tabs.length - 1),
                    onTap: (i) {
                      ref.read(_reads.notifier).show(p.tabs[i]);
                      widget.onTab?.call(p.tabs[i] == p.tab ? '' : p.tabs[i]);
                    },
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, context.space(10), pad, 0),
              sliver: FoundItems(found: widget.found, state: ref.watch(_reads), actions: widget.actions, bar: _bar),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, context.space(32)),
              sliver: SliverToBoxAdapter(
                child: FoundFoot(ref.watch(_reads), isPost: _isPost, onRetry: ref.read(_reads.notifier).retry),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _title(BuildContext context) => switch (_about.kind) {
    FindKinds.posts => inlineText(context, 'Post', 'پست'),
    FindKinds.feeds => inlineText(context, 'Feed', 'فید'),
    FindKinds.packs => inlineText(context, 'Starter pack', 'بسته‌ی آغازین'),
    FindKinds.lists => inlineText(context, 'List', 'فهرست'),
    FindKinds.servers || FindKinds.joined => inlineText(context, 'Server', 'سرور'),
    FindKinds.apps || FindKinds.bots => inlineText(context, 'App', 'برنامه'),
    FindKinds.tag => inlineText(context, 'Hashtag', 'هشتگ'),
    _ => networkName(_source.platform),
  };

  Widget _head(BuildContext context) {
    final p = _page;
    if (_isPost) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final f in p?.above ?? const <Found>[])
            FoundBox(
              child: FoundPostView(post: f, api: _api, onOpen: _open, onLink: _link, bar: _bar),
            ),
          FoundBox(
            key: _mainKey,
            child: FoundPostView(post: _about, api: _api, onOpen: _open, onLink: _link, bar: _bar, main: true),
          ),
          if (_now.list.hits.isNotEmpty) _Label(inlineText(context, 'Replies', 'پاسخ‌ها')),
        ],
      );
    }
    if (p == null && !_known) return const SizedBox.shrink();
    final a = _about;
    final scheme = Theme.of(context).colorScheme;
    final quiet = TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant);
    final facts = _facts(context, p);
    final about = a.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FoundBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p != null && p.banner.isNotEmpty)
                SizedBox(height: 120, child: FoundPicture(url: _api.mediaUrl(p.banner) ?? '', cacheWidth: 1200)),
              Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FoundAvatar(found: FoundAt(_source, a), api: _api, size: 68),
                        SizedBox(width: context.space(14)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      a.title,
                                      textDirection: textDirectionOf(a.title),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: context.weight(700),
                                        fontSize: context.text.heading,
                                      ),
                                    ),
                                  ),
                                  if (a.verified)
                                    Padding(
                                      padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 5)),
                                      child: Icon(
                                        AppIcons.badgeCheck,
                                        size: context.iconSize(17),
                                        color: scheme.primary,
                                        semanticLabel: inlineText(context, 'Verified', 'تأیید شده'),
                                      ),
                                    ),
                                ],
                              ),
                              if (a.handle.isNotEmpty)
                                a.author.isEmpty
                                    ? Text(
                                        isolated('@${a.handle.replaceFirst('@', '')}'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: quiet,
                                      )
                                    : InkWell(
                                        onTap: () => unawaited(
                                          _open(Found(kind: FindKinds.people, id: a.author, title: '', open: 'page')),
                                        ),
                                        child: Text(
                                          inlineText(
                                            context,
                                            'by ${isolated('@${a.handle}')}',
                                            'از ${isolated('@${a.handle}')}',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: quiet.copyWith(color: scheme.primary, fontWeight: context.weight(600)),
                                        ),
                                      ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (facts.isNotEmpty)
                      Padding(
                        padding: context.insets(const EdgeInsets.only(top: 14)),
                        child: Wrap(spacing: context.space(16), runSpacing: context.space(6), children: facts),
                      ),
                    if (about.isNotEmpty)
                      Padding(
                        padding: context.insets(const EdgeInsets.only(top: 12)),
                        child: FoundWords(about, onLink: _link),
                      ),
                    if (a.can.contains(FoundActs.like))
                      Padding(
                        padding: context.insets(const EdgeInsets.only(top: 14)),
                        child: _LikeIt(found: FoundAt(_source, a), actions: widget.actions),
                      ),
                    if (p != null && p.act.isNotEmpty && p.actUrl.isNotEmpty)
                      Padding(
                        padding: context.insets(const EdgeInsets.only(top: 14)),
                        child: FilledButton(
                          key: const ValueKey('found-page-act'),
                          onPressed: () => unawaited(widget.actions.leave(context, p.actUrl)),
                          child: Text(
                            p.act == 'install'
                                ? inlineText(context, 'Add it on Discord', 'افزودن در دیسکورد')
                                : inlineText(context, 'Join on Discord', 'عضویت در دیسکورد'),
                          ),
                        ),
                      ),
                    if (p != null && _why(context, p).isNotEmpty)
                      Padding(
                        padding: context.insets(const EdgeInsets.only(top: 10)),
                        child: Text(
                          _why(context, p),
                          style: TextStyle(fontSize: context.text.small, height: 1.45, color: scheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (p != null) ..._sections(context, p),
      ],
    );
  }

  /// Why the page stops where it does, in words the person can check.
  String _why(BuildContext context, FoundPage p) {
    if (p.note == 'server_closed') {
      return inlineText(
        context,
        'Discord shows a server’s messages only to its members, and lets only its own app join. Once you are in, its channels open here, under “Your servers”.',
        'دیسکورد پیام‌های سرور را فقط به اعضا نشان می‌دهد و عضویت فقط در برنامه‌ی خودش ممکن است. پس از عضویت، کانال‌هایش همین‌جا در «سرورهای شما» باز می‌شود.',
      );
    }
    if (p.act == 'install') {
      return inlineText(
        context,
        'Discord asks for your permission on its own page before an app is added.',
        'دیسکورد پیش از افزودن برنامه، در صفحه‌ی خودش از شما اجازه می‌گیرد.',
      );
    }
    return '';
  }

  List<Widget> _facts(BuildContext context, FoundPage? p) {
    final scheme = Theme.of(context).colorScheme;
    Widget one(String n, String label) => Text.rich(
      TextSpan(
        children: [
          if (n.isNotEmpty)
            TextSpan(
              text: '$n ',
              style: TextStyle(fontWeight: context.weight(700), color: scheme.onSurface),
            ),
          TextSpan(text: label),
        ],
        style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
      ),
    );
    return [
      for (final (key, v) in p?.facts ?? const <(String, int)>[])
        if (key == 'joined')
          one(
            '',
            inlineText(
              context,
              'Joined ${intl.DateFormat.yMMMM('en').format(DateTime.fromMillisecondsSinceEpoch(v))}',
              'عضو از ${intl.DateFormat.yMMMM('fa').format(DateTime.fromMillisecondsSinceEpoch(v))}',
            ),
          )
        else if (foundFactLabel(context, key) case final String label)
          one(shortCount(context, v), label),
    ];
  }

  /// What an app or server says of itself beyond its text.
  List<Widget> _sections(BuildContext context, FoundPage p) {
    final scheme = Theme.of(context).colorScheme;
    return [
      if (p.pictures.isNotEmpty)
        SizedBox(
          height: 176,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: p.pictures.length,
            separatorBuilder: (_, _) => SizedBox(width: context.space(8)),
            itemBuilder: (context, i) {
              final url = _api.mediaUrl(p.pictures[i].url) ?? '';
              return GestureDetector(
                onTap: () => openMediaUrl(context, url: url, name: p.pictures[i].name, mime: p.pictures[i].mime),
                child: CornerClip(
                  corners: context.corners(16),
                  child: SizedBox(width: 290, child: FoundPicture(url: url, cacheWidth: 900)),
                ),
              );
            },
          ),
        ),
      if (p.commands.isNotEmpty) ...[
        _Label(inlineText(context, 'What it can do', 'چه کارهایی می‌کند')),
        FoundBox(
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 16, vertical: 6)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (name, text) in p.commands)
                  Padding(
                    padding: context.insets(const EdgeInsets.symmetric(vertical: 7)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontWeight: context.weight(700),
                            fontSize: context.text.body,
                            color: scheme.primary,
                          ),
                        ),
                        if (text.isNotEmpty)
                          Text(
                            text,
                            textDirection: textDirectionOf(text),
                            style: TextStyle(fontSize: context.text.label, height: 1.4, color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (p.tags.isNotEmpty)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 12)),
          child: Wrap(
            spacing: context.space(6),
            runSpacing: context.space(6),
            children: [
              for (final t in p.tags)
                Container(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 11, vertical: 5)),
                  decoration: ShapeDecoration(
                    color: context.surfaceColor(SurfaceRole.inset),
                    shape: context.style.shapeOf(context.corners(20)),
                  ),
                  child: Text(
                    t,
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      if (p.links.isNotEmpty)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 8)),
          child: Wrap(
            spacing: context.space(4),
            children: [
              for (final l in p.links)
                TextButton.icon(
                  onPressed: () => _link(l.url),
                  icon: Icon(AppIcons.link, size: context.iconSize(16)),
                  label: Text(
                    l.label.isEmpty ? (Uri.tryParse(l.url)?.host ?? l.url) : foundLinkLabel(context, l.label),
                  ),
                ),
            ],
          ),
        ),
    ];
  }
}

/// Likes a feed, or takes it back with another tap.
class _LikeIt extends StatelessWidget {
  const _LikeIt({required this.found, required this.actions});
  final FoundAt found;
  final FoundActions actions;

  @override
  Widget build(BuildContext context) {
    final on = actions.search.deeds.did(found, FoundActs.like);
    final label = Text(on ? inlineText(context, 'Liked', 'پسندیده‌اید') : inlineText(context, 'Like', 'پسندیدن'));
    final icon = Icon(on ? AppIcons.heartFilled : AppIcons.heart, size: context.iconSize(18));
    const key = ValueKey('found-page-like');
    void tap() => unawaited(actions.act(context, found, FoundActs.like));
    return on
        ? FilledButton.tonalIcon(key: key, onPressed: tap, icon: icon, label: label)
        : FilledButton.icon(key: key, onPressed: tap, icon: icon, label: label);
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(4, 14, 4, 6)),
    child: Text(
      text,
      style: TextStyle(
        fontSize: context.text.label,
        fontWeight: context.weight(700),
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
