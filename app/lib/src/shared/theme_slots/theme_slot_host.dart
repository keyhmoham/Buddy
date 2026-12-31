import 'package:flutter/material.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/utils/deferred_loader.dart';
import '../../design/customization/app_style.dart';
import '../../design/customization/theme_ui_spec.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/page_app_bar.dart';
import '../../design/widgets/panel_empty.dart';
import '../navigation/app_paths.dart';
import '../navigation/app_routes.dart';
import 'theme_elpian_surface.dart' deferred as theme_surface;

/// The Elpian theme surface library, loaded on first use (once).
final _themeSurface = DeferredLoader(() => theme_surface.loadLibrary());

/// Loads the Elpian theme surface library.
Future<void> loadThemeSurfaces() async => _themeSurface.ensure();

/// Reads the active pack's [ThemeUiSpec].
ThemeUiSpec themeUiOf(BuildContext context) => AppStyle.maybeOf(context)?.ui ?? const ThemeUiSpec();

bool themeSlotDisabled(BuildContext context, String slot) => themeUiOf(context).isDisabled(slot);

ThemeSurfaceSpec? themeSlotSurface(BuildContext context, String slot) => themeUiOf(context).surfaceFor(slot);

ThemeIslandSpec? themeIslandOf(BuildContext context, String id) => themeUiOf(context).islandFor(id);

/// Composes a built-in UI [child] with optional theme disable / Elpian attach.
///
/// The Elpian engine library is deferred: default packs (no slot surfaces)
/// never download it on the critical path.
class ThemeSlotHost extends StatelessWidget {
  const ThemeSlotHost({
    super.key,
    required this.slot,
    required this.child,
    this.elpianPadding,
    this.spaceId = '',
    this.roomId = '',
  });

  final String slot;
  final Widget child;
  final EdgeInsetsGeometry? elpianPadding;
  final String spaceId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final ui = themeUiOf(context);
    if (ui.isDisabled(slot)) return const SizedBox.shrink();

    final surface = ui.surfaceFor(slot);
    if (surface == null || surface.isEmpty) return child;

    return _DeferredThemePanel(
      surface: surface,
      slot: slot,
      elpianPadding: elpianPadding,
      spaceId: spaceId,
      roomId: roomId,
      child: child,
    );
  }
}

class _DeferredThemePanel extends StatefulWidget {
  const _DeferredThemePanel({
    required this.surface,
    required this.slot,
    required this.child,
    this.elpianPadding,
    this.spaceId = '',
    this.roomId = '',
  });

  final ThemeSurfaceSpec surface;
  final String slot;
  final Widget child;
  final EdgeInsetsGeometry? elpianPadding;
  final String spaceId;
  final String roomId;

  @override
  State<_DeferredThemePanel> createState() => _DeferredThemePanelState();
}

class _DeferredThemePanelState extends State<_DeferredThemePanel> {
  bool _ready = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    // Loaded already: draw the panel in this frame, with no flash of the
    // built-in UI.
    _ready = _themeSurface.isLoaded;
    if (!_ready) _load();
  }

  Future<void> _load() async {
    try {
      await _themeSurface.ensure();
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return widget.child;
    if (!_ready) return widget.child;

    final surface = widget.surface;
    final panel = theme_surface.ThemeElpianSurface(
      source: surface.elpian,
      slot: widget.slot,
      hostChild: surface.mode == ThemeSurfaceMode.wrap ? widget.child : null,
      padding: widget.elpianPadding,
      spaceId: widget.spaceId,
      roomId: widget.roomId,
    );

    return switch (surface.mode) {
      ThemeSurfaceMode.replace => panel,
      ThemeSurfaceMode.before => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [panel, widget.child],
      ),
      ThemeSurfaceMode.after => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [widget.child, panel],
      ),
      ThemeSurfaceMode.wrap => _WrapWithHostFallback(panel: panel, source: surface.elpian, child: widget.child),
    };
  }
}

class _WrapWithHostFallback extends StatelessWidget {
  const _WrapWithHostFallback({required this.panel, required this.child, required this.source});

  final Widget panel;
  final Widget child;
  final ThemeElpianSource source;

  bool get _declaresHost {
    final inline = source.inline;
    if (inline == null) return false;
    return _treeDeclaresHost(inline);
  }

  static bool _treeDeclaresHost(Map<String, dynamic> node) {
    final type = '${node['type'] ?? ''}'.toLowerCase();
    if (type == 'themehostchild' || type == 'hostchild' || type == 'theme_host_child') {
      return true;
    }
    final props = node['props'];
    if (props is Map && '${props['slot'] ?? ''}'.toLowerCase() == 'host') {
      return true;
    }
    final children = node['children'];
    if (children is List) {
      for (final c in children) {
        if (c is Map && _treeDeclaresHost(Map<String, dynamic>.from(c))) {
          return true;
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (_declaresHost || source.hasProgram) return panel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [panel, child],
    );
  }
}

/// Full-screen / section host for a theme island plugin.
class ThemeIslandHost extends StatelessWidget {
  const ThemeIslandHost({super.key, required this.island, this.spaceId = '', this.roomId = '', this.padding});

  final ThemeIslandSpec island;
  final String spaceId;
  final String roomId;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (themeSlotDisabled(context, island.id)) {
      return const SizedBox.shrink();
    }
    return _DeferredThemeIsland(island: island, spaceId: spaceId, roomId: roomId, padding: padding);
  }
}

class _DeferredThemeIsland extends StatefulWidget {
  const _DeferredThemeIsland({required this.island, this.spaceId = '', this.roomId = '', this.padding});

  final ThemeIslandSpec island;
  final String spaceId;
  final String roomId;
  final EdgeInsetsGeometry? padding;

  @override
  State<_DeferredThemeIsland> createState() => _DeferredThemeIslandState();
}

class _DeferredThemeIslandState extends State<_DeferredThemeIsland> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _ready = _themeSurface.isLoaded;
    if (!_ready) {
      _themeSurface.ensure()?.then((_) {
        if (mounted) setState(() => _ready = true);
      }).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    }
    return theme_surface.ThemeElpianSurface(
      source: widget.island.elpian,
      slot: widget.island.id,
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      padding: widget.padding,
    );
  }
}

/// Opens a theme island as a full page.
Future<void> openThemeIslandPage(
  BuildContext context,
  ThemeIslandSpec island, {
  String spaceId = '',
  String roomId = '',
}) {
  // Over one room it shows that room: only the person's own page has an address.
  if (spaceId.isEmpty) return AppRoutes.current.open(context, AppPaths.themePage(island.id));
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: PageAppBar(title: Text(island.title)),
        body: SafeArea(
          child: ThemeIslandHost(island: island, spaceId: spaceId, roomId: roomId),
        ),
      ),
    ),
  );
}

/// The page of the island [id] of the theme in use.
class ThemeIslandPage extends StatelessWidget {
  const ThemeIslandPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final island = themeIslandOf(context, id);
    return Scaffold(
      appBar: PageAppBar(title: Text(island?.title ?? '')),
      body: island == null
          ? PanelEmpty(
              icon: AppIcons.palette,
              title: inlineText(context, 'This page is not here', 'این صفحه پیدا نشد'),
              message: inlineText(
                context,
                'It belongs to a theme that is not in use.',
                'این صفحه از پوسته‌ای است که اکنون فعال نیست.',
              ),
            )
          : SafeArea(child: ThemeIslandHost(island: island)),
    );
  }
}
