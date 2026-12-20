import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/default_theme_packs.dart';
import '../../../core/theme/theme_pack.dart';
import '../../../core/theme/theme_pack_controller.dart';
import '../../../data/models/bot.dart';
import '../../../shared/widgets/scroll_header.dart';
import '../../../shared/widgets/panel_empty.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/sky_ui.dart';
import 'theme_studio_screen.dart';

/// Discover / apply installable theme packs (builtins + marketplace).
class ThemesStoreScreen extends StatefulWidget {
  const ThemesStoreScreen({
    super.key,
    required this.dependencies,
    this.embedded = false,
  });

  final AppDependencies dependencies;
  final bool embedded;

  @override
  State<ThemesStoreScreen> createState() => _ThemesStoreScreenState();
}

class _ThemesStoreScreenState extends State<ThemesStoreScreen> {
  List<MarketListing> _listings = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.dependencies.service.fetchMarket(
        type: 'theme',
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _listings = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _applyBuiltin(ThemePack pack) async {
    await applyBuiltinThemePack(context, widget.dependencies, pack);
    if (mounted) setState(() {});
  }

  Future<void> _installListing(MarketListing listing) async {
    await installThemeListingAndApply(context, widget.dependencies, listing);
    if (mounted) setState(() {});
  }

  Future<void> _openStudio() async {
    await showThemeStudio(context, widget.dependencies);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final activeId = ThemePackScope.maybeOf(context)?.pack.id;
    final body = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: withScrollHeader(context, [
          _SectionHeader(
            title: context.l10n.includedWithDecillion,
            action: FilledButton.tonalIcon(
              onPressed: _openStudio,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(context.l10n.create),
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _PosterGrid(
            posters: [
              for (final pack in DefaultThemePacks.all)
                _ThemePoster(
                  name: context.l10n.dataLoose(pack.meta.name),
                  description: context.l10n.data(pack.meta.description),
                  colors: pack.meta.previewColors,
                  active: activeId == pack.id,
                  onApply: () => _applyBuiltin(pack),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: context.l10n.fromTheStore),
          const SizedBox(height: AppSpacing.sm),
          if (_loading)
            const SkeletonList(itemCount: 3)
          else if (_error != null)
            PanelEmpty(
              icon: Icons.error_outline_rounded,
              title: context.l10n.couldNotLoadThemes,
              message: context.l10n.pullToRetry('$_error'),
            )
          else if (_listings.isEmpty)
            PanelEmpty(
              icon: Icons.storefront_outlined,
              title: context.l10n.noPublishedThemesYet,
              message:
                  context.l10n.createOneInThemeStudioOr,
            )
          else
            _PosterGrid(
              posters: [
                for (final listing in _listings)
                  _ThemePoster(
                    name: listing.name,
                    description: listing.description,
                    colors: const [],
                    price: listing.price <= 0 ? context.l10n.free : '${listing.price}',
                    active: activeId != null && ThemePackScope.maybeOf(context)?.listingId == listing.id,
                    onApply: () => _installListing(listing),
                  ),
              ],
            ),
        ]),
      ),
    );
    return body;
  }
}

/// A section's title, with an action at its end.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.2),
            ),
          ),
          ?action,
        ],
      );
}

/// Theme posters in as many columns as fit: two on a phone, more on a wide page.
class _PosterGrid extends StatelessWidget {
  const _PosterGrid({required this.posters});

  final List<Widget> posters;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = (width / 170).floor().clamp(2, 5);
          final tile = (width - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final p in posters) SizedBox(width: tile, height: 248, child: p)],
          );
        },
      );
}

class _ThemePoster extends StatelessWidget {
  const _ThemePoster({
    required this.name,
    required this.description,
    required this.colors,
    required this.active,
    required this.onApply,
    this.price,
  });

  final String name;
  final String description;
  final List<Color> colors;
  final bool active;
  final VoidCallback onApply;
  final String? price;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SoftCard(
      selected: active,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Swatch(
            colors: colors.isEmpty ? [scheme.primary, scheme.tertiary] : colors,
          ),
          const SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (description.isNotEmpty)
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.25,
                  ),
            ),
          const Spacer(),
          Row(
            children: [
              if (price != null)
                Text(
                  price!,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              const Spacer(),
              FilledButton(
                onPressed: active ? null : onApply,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(active ? context.l10n.active : context.l10n.apply),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final shown = colors.take(4).toList();
    return SizedBox(
      height: 92,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppShape.borderRadius(context, 16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .7),
          ),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: shown.length == 1 ? [shown.first, shown.first] : shown,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Row(
              children: [
                for (final color in shown.take(3))
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: .85),
                        width: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// Applies one of the themes that ship with Decillion.
Future<void> applyBuiltinThemePack(
  BuildContext context,
  AppDependencies dependencies,
  ThemePack pack,
) async {
  final packs = ThemePackScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  await packs.applyBuiltin(pack.id);
  // Drop the account-level store apply so login cannot restore it.
  try {
    await dependencies.service.uninstallActiveTheme();
  } catch (_) {}
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.applied(l10n.dataLoose(pack.meta.name)))),
  );
}

/// Installs a theme from the Store and switches to it.
Future<void> installThemeListingAndApply(
  BuildContext context,
  AppDependencies dependencies,
  MarketListing listing,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final packs = ThemePackScope.of(context);
  try {
    await dependencies.service.installThemeListing(listing.id);
    final active = await dependencies.service.fetchActiveTheme();
    if (active != null) {
      await packs.syncFromServer(
        next: active.pack,
        listing: listing.id,
        botId: listing.botId,
      );
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.themeApplied(listing.name))),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.couldNotInstallTheme(e))),
    );
  }
}
