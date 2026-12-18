import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_dependencies.dart';
import '../../core/theme/app_shape.dart';
import '../../core/theme/default_theme_packs.dart';
import '../../data/models/bot.dart';
import '../../shared/widgets/bot_avatar.dart';
import '../../shared/widgets/glass_surface.dart';
import '../home/presentation/workspace_entry.dart' as entry;
import 'explore_market.dart' as store;
import 'explore_text.dart';

/// The Store on the Explore page: the person's own bots, then shelves of
/// trending agents, apps and themes with Get / Open / Apply on each item.
/// Headers lead to the full Store screens.
class ExploreShelves extends StatefulWidget {
  const ExploreShelves({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<ExploreShelves> createState() => _ExploreShelvesState();
}

class _ExploreShelvesState extends State<ExploreShelves> {
  List<Bot> _mine = const [];
  List<MarketListing> _agents = const [];
  List<MarketListing> _apps = const [];
  List<MarketListing> _themes = const [];
  bool _loaded = false;

  AppDependencies get deps => widget.dependencies;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<T> _safe<T>(Future<T> f, T fallback) async {
    try {
      return await f;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _load() async {
    final service = deps.service;
    final results = await Future.wait([
      _safe<List<Bot>>(service.fetchBots(limit: 20), const []),
      _safe<List<MarketListing>>(
        service.fetchMarket(type: 'agent', limit: 8),
        const [],
      ),
      _safe<List<MarketListing>>(
        service.fetchMarket(type: 'tool', limit: 8),
        const [],
      ),
      _safe<List<MarketListing>>(
        service.fetchMarket(type: 'theme', limit: 6),
        const [],
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _mine = results[0] as List<Bot>;
      _agents = results[1] as List<MarketListing>;
      _apps = results[2] as List<MarketListing>;
      _themes = results[3] as List<MarketListing>;
      _loaded = true;
    });
  }

  bool _owns(MarketListing l) => _mine.any((b) => b.id == l.botId);

  Future<void> _get(MarketListing l) async {
    if (_owns(l)) return _open(l.name, l.isApp, l.botId);
    if (await store.addListing(context, deps, l)) await _load();
  }

  Future<void> _open(String name, bool app, String id) =>
      entry.showExploreEntity(
        context,
        deps,
        section: app ? 'Apps' : 'Agents',
        title: name,
        id: id,
      );

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final packs = DefaultThemePacks.all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          title: exploreText(context, 'My bots', 'ربات‌های من'),
          link: exploreText(context, 'Library ›', 'کتابخانه ›'),
          onLink: () => store.openStore(context, deps),
        ),
        SizedBox(
          height: 86,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final b in _mine.take(12))
                _MyBot(bot: b, onTap: () => _open(b.name, b.isTool, b.id)),
              _NewBot(onTap: () => store.openStore(context, deps)),
            ],
          ),
        ),
        if (_agents.isNotEmpty) ...[
          _Header(
            title: exploreText(context, 'Trending agents', 'عامل‌های پرطرفدار'),
            link: exploreText(context, 'See all ›', 'همه ›'),
            onLink: () => store.openStore(context, deps),
          ),
          _Rail(
            children: [
              for (final l in _agents)
                _ListingCard(
                  listing: l,
                  owned: _owns(l),
                  onTap: () => _get(l),
                ),
            ],
          ),
        ],
        if (_apps.isNotEmpty) ...[
          _Header(
            title: exploreText(context, 'Apps', 'برنامه‌ها'),
            link: exploreText(context, 'See all ›', 'همه ›'),
            onLink: () => store.openStore(context, deps),
          ),
          _Rail(
            children: [
              for (final l in _apps)
                _ListingCard(
                  listing: l,
                  owned: _owns(l),
                  onTap: () => _get(l),
                ),
            ],
          ),
        ],
        _Header(
          title: exploreText(context, 'Themes', 'پوسته‌ها'),
          link: exploreText(context, 'Studio ›', 'استودیو ›'),
          onLink: () => store.openThemeStudio(context, deps),
        ),
        _Rail(
          height: 118,
          children: [
            for (final pack in packs)
              _ThemeCard(
                name: pack.meta.name,
                colors: pack.meta.previewColors,
                onTap: () => store.applyBuiltinTheme(context, deps, pack),
              ),
            for (final l in _themes)
              _ThemeCard(
                name: l.name,
                colors: const [],
                onTap: () => store.applyListingTheme(context, deps, l),
              ),
          ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.link, required this.onLink});
  final String title;
  final String link;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 0, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(
            onPressed: onLink,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              link,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.children, this.height = 186});
  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: children.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => children[i],
        ),
      );
}

class _MyBot extends StatelessWidget {
  const _MyBot({required this.bot, required this.onTap});
  final Bot bot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 66,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.primary, width: 2),
              ),
              child: BotAvatar(bot: bot, radius: 24),
            ),
            const SizedBox(height: 5),
            Text(
              bot.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewBot extends StatelessWidget {
  const _NewBot({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 66,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: scheme.primary.withValues(alpha: .7),
                  width: 1.6,
                ),
              ),
              child: Icon(Icons.add_rounded, color: scheme.primary),
            ),
            const SizedBox(height: 5),
            Text(
              exploreText(context, 'New', 'جدید'),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.owned,
    required this.onTap,
  });
  final MarketListing listing;
  final bool owned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 132,
      child: GlassSurface(
        borderRadius: AppShape.borderRadius(context, 18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BotAvatar.fromFields(
                id: listing.botId,
                name: listing.name,
                kind: listing.isApp ? 'tool' : 'agent',
                avatar: listing.avatar,
                radius: 21,
              ),
              const SizedBox(height: 8),
              Text(
                listing.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Text(
                  listing.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.25,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(
                    owned
                        ? exploreText(context, 'Open', 'باز کردن')
                        : exploreText(context, 'Get', 'دریافت'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.name,
    required this.colors,
    required this.onTap,
  });
  final String name;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final swatch = colors.length >= 2
        ? colors.take(3).toList()
        : [scheme.primary, scheme.tertiary];
    return SizedBox(
      width: 112,
      child: GlassSurface(
        borderRadius: AppShape.borderRadius(context, 18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: swatch,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
