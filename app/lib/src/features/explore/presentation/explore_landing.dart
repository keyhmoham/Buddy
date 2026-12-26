import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/when.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/post.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar.dart';
import '../../assistant/presentation/assistant_common.dart';
import '../../assistant/presentation/tasks_panel.dart';
import '../../assistant/presentation/today_controller.dart';
import '../../messengers/presentation/found/found_actions.dart';
import '../../messengers/presentation/found/found_sheets.dart';
import '../../messengers/presentation/found/network_results.dart';
import '../../workspace/presentation/workspace_entry.dart' as entry;
import 'channels_page.dart';
import 'explore_market.dart' as market;
import 'explore_search.dart';
import '../../../design/customization/app_style.dart';
import '../../../domain/models/found_at.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../messengers/presentation/found/found_page.dart';

/// Explore at rest: the day, the places to go, what is popular in the person's
/// messengers and what those they follow wrote.
class ExploreLanding extends StatefulWidget {
  const ExploreLanding({
    super.key,
    required this.dependencies,
    required this.search,
    required this.today,
    required this.posts,
    required this.onFollowing,
    this.shown = true,
  });

  final AppDependencies dependencies;
  final ExploreSearchController search;
  final TodayController today;

  /// The newest posts of those the person follows.
  final List<SocialPost> posts;
  final VoidCallback onFollowing;

  /// Whether the page is on screen: the messengers are asked for what is
  /// popular only then.
  final bool shown;

  @override
  State<ExploreLanding> createState() => _ExploreLandingState();
}

class _ExploreLandingState extends State<ExploreLanding> {
  static const _few = 3, _fewPosts = 2;
  String? _opening;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(ExploreLanding old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    if (!widget.shown) return;
    // Not while building: the answer notifies this page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.search.askPopular());
    });
  }

  Future<void> _open(FoundActions actions, FoundAt f) async {
    if (_opening != null) return;
    setState(() => _opening = f.hit.id);
    try {
      await actions.open(context, f);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  /// The page of channels; without connected messengers, the tab of the search.
  void _channels() {
    final net = widget.search.network;
    if (net == null) return widget.search.setScope(ExploreScope.channels);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ChannelsPage(dependencies: widget.dependencies, choices: net),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.dependencies;
    final c = widget.search;
    String t(String en, String fa) => inlineText(context, en, fa);
    final popular = c.popular;
    final channels = <FoundAt>[
      if (popular != null)
        for (final kind in const [FindKinds.channels, FindKinds.feeds])
          for (final f in popular.hitsOf({kind}))
            if (!f.hit.joined) f,
    ];
    final posts = widget.posts.take(_fewPosts).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodayCard(controller: widget.today, dependencies: deps),
        SectionTitle(t('Discover', 'کشف کنید')),
        _Tiles(
          children: [
            PlaceTile(
              icon: AppIcons.megaphone,
              label: t('Channels', 'کانال‌ها'),
              onTap: _channels,
            ),
            PlaceTile(
              icon: AppIcons.miniApps,
              label: t('Mini apps', 'مینی‌اپ‌ها'),
              onTap: () => c.setScope(ExploreScope.apps),
            ),
            PlaceTile(
              icon: AppIcons.bot,
              label: t('Agents & apps', 'عامل‌ها و برنامه‌ها'),
              onTap: () => unawaited(market.openMarket(context, deps)),
            ),
            PlaceTile(
              icon: AppIcons.palette,
              label: t('Themes', 'پوسته‌ها'),
              onTap: () => unawaited(market.openThemes(context, deps)),
            ),
          ],
        ),
        if (channels.isNotEmpty) ...[
          SectionTitle(
            t('Popular channels', 'کانال‌های محبوب'),
            more: t('More', 'بیشتر'),
            onMore: _channels,
          ),
          ListCard(
            children: [
              for (final f in channels.take(_few))
                _popularRow(foundActions(deps, popular!), f),
            ],
          ),
        ],
        SectionTitle(
          t('From those you follow', 'از دنبال‌شده‌ها'),
          more: t('More', 'بیشتر'),
          onMore: widget.onFollowing,
        ),
        ListCard(
          children: [
            if (posts.isEmpty)
              AppRow(
                leading: const IconTile(AppIcons.feed),
                title: t('Nothing new yet', 'هنوز چیز تازه‌ای نیست'),
                subtitle: Text(
                  t(
                    'Posts of the people and spaces you follow show here.',
                    'پست‌های کسانی که دنبال می‌کنید اینجا می‌آید.',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
                end: const RowArrow(),
                onTap: widget.onFollowing,
              ),
            for (final p in posts) _postRow(p),
          ],
        ),
      ],
    );
  }

  Widget _popularRow(FoundActions actions, FoundAt f) => FoundRow(
    key: ValueKey('popular-${f.source.key}-${f.hit.id}'),
    found: f,
    actions: actions,
    query: '',
    brief: true,
    busy: _opening == f.hit.id,
    onTap: () => unawaited(_open(actions, f)),
  );

  Widget _postRow(SocialPost p) {
    final name = postAuthor(p, inlineText(context, 'Post', 'پست'));
    return AppRow(
      key: ValueKey('followed-${p.id}'),
      leading: AppAvatar(name, avatar: p.authorAvatar),
      title: name,
      titleDirection: textDirectionOf(name),
      subtitle: SizedBox(
        width: double.infinity,
        child: markedText(
          context,
          postLine(p.body),
          '',
          maxLines: 1,
          style: AppRow.subtitleStyle(context),
        ),
      ),
      time: agoOf(context, p.createdAt),
      onTap: () => unawaited(
        entry.showExplorePost(context, widget.dependencies, p),
      ),
    );
  }
}

/// Two tiles in a line, as high as the higher of them.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: context.space(8),
    children: [
      for (var i = 0; i < children.length; i += 2)
        IntrinsicHeight(
          child: Row(
            spacing: context.space(8),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              Expanded(child: children[i + 1]),
            ],
          ),
        ),
    ],
  );
}

/// The day in one card: how much of it is done, what waits for the person and
/// what comes next. A tap opens the day's page.
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.controller,
    required this.dependencies,
  });

  final TodayController controller;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      // A node without tasks has no day to show.
      if (!controller.loaded || !controller.available) {
        return const SizedBox.shrink();
      }
      final n = localDigits(context, '${controller.needsYou}');
      final title = controller.needsYou > 0
          ? inlineText(
              context,
              controller.needsYou == 1
                  ? '1 task is waiting for you'
                  : '$n tasks are waiting for you',
              '$n کار منتظر شماست',
            )
          : inlineText(
              context,
              'Nothing is waiting for you',
              'کاری منتظر شما نیست',
            );
      return Padding(
        padding: context.insets(const EdgeInsets.only(top: 12)),
        child: GlassSurface(
          key: const ValueKey('home-assistant'),
          borderRadius: context.corners(AppShape.inner),
          onTap: () async {
            await showTasksPanel(context, dependencies);
            await controller.load();
          },
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
            child: Row(
              children: [
                TodayRing(done: controller.done, total: controller.total),
                SizedBox(width: context.metrics.rowGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.titleStyle(context),
                      ),
                      SizedBox(height: context.space(1)),
                      Text(
                        _next(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.subtitleStyle(context),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: context.metrics.rowGap),
                const RowArrow(),
              ],
            ),
          ),
        ),
      );
    },
  );

  /// The next event of the day, else what the brief leads with, else what the
  /// agents are doing.
  String _next(BuildContext context) {
    final content = controller.briefContent;
    final now = DateTime.now();
    for (final e in jsonList(content['calendar'])) {
      final at = DateTime.tryParse('${e['start']}')?.toLocal();
      if (at == null || at.isBefore(now)) continue;
      final time = clockOf(context, at);
      return inlineText(
        context,
        '${e['summary']}, at $time',
        '${isolated('${e['summary']}')}، ساعت $time',
      );
    }
    for (final e in [
      ...jsonList(content['needs_you']),
      ...jsonList(content['tasks']),
    ]) {
      final line = [
        '${e['subject'] ?? ''}',
        '${e['reason'] ?? ''}',
      ].where((s) => s.isNotEmpty).map(isolated).join(' · ');
      if (line.isNotEmpty) return line;
    }
    final working = localDigits(context, '${controller.working}');
    return controller.working > 0
        ? inlineText(
            context,
            '$working in progress',
            '$working کار در حال انجام',
          )
        : inlineText(
            context,
            'Your day and your tasks',
            'برنامه‌ی روز و کارهای شما',
          );
  }
}

/// How many of the day's tasks are done, as a ring around the count.
class TodayRing extends StatelessWidget {
  const TodayRing({
    super.key,
    required this.done,
    required this.total,
    this.size = 44,
  });
  final int done, total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: inlineText(
        context,
        '$done of $total tasks done',
        '${localDigits(context, '$done')} از ${localDigits(context, '$total')} کار انجام شده',
      ),
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RingPainter(
          total == 0 ? 0 : done / total,
          p.accent,
          p.track,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Padding(
              padding: context.insets(const EdgeInsets.all(6)),
              child: FittedBox(
                child: Text(
                  localDigits(context, '$done/$total'),
                  style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: context.weight(700),
                    color: p.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.part, this.color, this.track);
  final double part;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final box = (Offset.zero & size).deflate(2);
    canvas.drawArc(box, 0, math.pi * 2, false, pen..color = track);
    canvas.drawArc(
      box,
      -math.pi / 2,
      math.pi * 2 * part.clamp(0, 1),
      false,
      pen..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.part != part || old.color != color || old.track != track;
}
