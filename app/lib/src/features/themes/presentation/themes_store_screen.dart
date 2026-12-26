import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/app_dependencies.dart';
import 'studio/theme_studio_screen.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/customization/theme_pack_codec.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';

/// Discover / apply installable theme packs (builtins + marketplace).
class ThemesStoreScreen extends StatefulWidget {
  const ThemesStoreScreen({
    super.key,
    required this.dependencies,
  });

  final AppDependencies dependencies;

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
    final scope = ThemePackScope.maybeOf(context);
    final activeId = scope?.pack.id;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(context.l10n.themes),
        actions: [
          RoundAction(
            icon: AppIcons.plus,
            tooltip: context.l10n.create,
            primary: true,
            onPressed: _openStudio,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            context.metrics.gutter,
            0,
            context.metrics.gutter,
            context.space(24) + MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: [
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
                if (!_loading && _error == null)
                  for (final listing in _listings)
                    _ThemePoster(
                      name: listing.name,
                      description: listing.description,
                      colors: const [],
                      price: listing.price <= 0
                          ? null
                          : localDigits(
                              context,
                              formatLedgerCredits(listing.price),
                            ),
                      active:
                          activeId != null && scope?.listingId == listing.id,
                      onApply: () => _installListing(listing),
                    ),
              ],
            ),
            if (_loading)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 12)),
                child: const SkeletonListTile(),
              )
            else if (_error != null)
              NothingHere(
                icon: AppIcons.warning,
                title: context.l10n.couldNotLoadThemes,
                text: _error!,
                below: Center(
                  child: RowButton(
                    label: context.l10n.tryAgain,
                    onPressed: _load,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Themes in as many columns as fit: two on a phone, more on a wide page. The
/// cards of a line are as high as its highest.
class _PosterGrid extends StatelessWidget {
  const _PosterGrid({required this.posters});

  static const _gap = 10.0;
  final List<Widget> posters;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = (box.maxWidth / 170).floor().clamp(2, 5);
      return Column(
        spacing: _gap,
        children: [
          for (var i = 0; i < posters.length; i += columns)
            IntrinsicHeight(
              child: Row(
                spacing: _gap,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var k = i; k < i + columns; k++)
                    Expanded(
                      child: k < posters.length
                          ? posters[k]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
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
    final p = context.palette;
    final shown = colors.isEmpty ? [p.accent, p.soft] : colors.take(3).toList();
    final label = TextStyle(
      fontSize: context.text.label,
      fontWeight: context.weight(700),
    );
    return GlassSurface(
      borderRadius: context.corners(AppShape.inner),
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(8, 8, 8, 12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 96,
              decoration: ShapeDecoration(
                shape: context.style.shapeOf(context.corners(16), side: BorderSide(color: p.divider)),
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: shown.length == 1
                      ? [shown.first, shown.first]
                      : shown,
                ),
              ),
            ),
            SizedBox(height: context.space(8)),
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 4)),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppRow.titleStyle(context),
              ),
            ),
            if (description.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 4)),
                child: Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
              ),
            const Spacer(),
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 4)),
              child: SizedBox(
                height: 48,
                child: active
                    ? Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          context.l10n.active,
                          style: label.copyWith(color: p.accentText),
                        ),
                      )
                    : Row(
                        children: [
                          RowButton(
                            label: context.l10n.apply,
                            onPressed: onApply,
                          ),
                          if (price != null) ...[
                            SizedBox(width: context.space(8)),
                            Expanded(
                              child: Text(
                                price!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: label.copyWith(color: p.secondary),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ],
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
        next: ThemePackCodec.decode(active.packJson),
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
