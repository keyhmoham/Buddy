import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/theme_pack_codec.dart';
import '../../../../design/customization/theme_pack_controller.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../shared/app_dependencies.dart';
import '../../data/theme_draft_store.dart';
import '../../domain/studio_scope.dart';
import 'studio_canvas.dart';
import 'studio_deck.dart';
import 'studio_scenes.dart';
import 'studio_sheets.dart';
import 'theme_studio_model.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/theme/shapes.dart';

Future<void> showThemeStudio(
  BuildContext context,
  AppDependencies dependencies,
) => showFloatingPanel(
  context,
  ThemeStudioScreen(dependencies: dependencies),
  maxWidth: 1240,
);

/// Makes a theme by touching it. The app as the theme draws it is always in
/// sight, in light and dark at once: tap a part to change that part, or turn
/// a few big dials for the feel of the whole. Every step can be taken back,
/// and the standards keep each of them readable and easy to use.
class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen> {
  ThemeStudioModel? _made;
  ThemeStudioModel get _model => _made!;

  StudioScene _scene = StudioScene.chats;
  double _share = .5;
  bool _before = false;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _made ??= ThemeStudioModel(
      name: context.l10n.myTheme,
      brightness: Theme.of(context).brightness,
      store: const ThemeDraftStore(),
    )..resume();
  }

  @override
  void dispose() {
    _made?.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final how = await finishTheme(context, _model);
    if (how == null || !mounted) return;
    final pack = _model.finished();
    if (pack == null) return;
    final themes = ThemePackScope.of(context);
    if (how == StudioEnd.tryOn) {
      await themes.apply(pack);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            inLanguage(
              '${pack.meta.name} is on now.',
              '«${pack.meta.name}» روشن شد.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await widget.dependencies.service.createTheme(
        name: pack.meta.name,
        description: pack.meta.description,
        packJson: pack.encode(),
        publish: how == StudioEnd.publish,
      );
      await themes.apply(
        pack,
        listing: created.listingId,
        botId: created.themeId,
      );
      await _model.done();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) _model.error = '$e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: ListenableBuilder(
      listenable: _model,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 760;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              if (_model.error case final error?)
                Padding(
                  padding: context.insets(
                    const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  ),
                  child: Text(
                    error,
                    style: TextStyle(color: context.palette.danger),
                  ),
                ),
              Expanded(
                child: wide ? _wide(context, box) : _narrow(context, box),
              ),
            ],
          );
        },
      ),
    ),
  );

  // -- Bars -----------------------------------------------------------------

  Widget _header(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(8, 8, 12, 8)),
    child: Row(
      children: [
        IconButton(
          tooltip: context.l10n.close,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close),
        ),
        Expanded(child: _verdict(context)),
        IconButton(
          tooltip: inLanguage('Undo', 'برگرداندن'),
          onPressed: _model.canUndo ? _model.undo : null,
          icon: const Icon(AppIcons.undo2),
        ),
        IconButton(
          tooltip: inLanguage('Redo', 'دوباره'),
          onPressed: _model.canRedo ? _model.redo : null,
          icon: const Icon(AppIcons.redo2),
        ),
        IconButton(
          tooltip: inLanguage('Surprise me', 'غافلگیرم کن'),
          onPressed: _model.surprise,
          icon: const Icon(AppIcons.spark),
        ),
        SizedBox(width: context.space(4)),
        FilledButton(
          onPressed: _busy ? null : _finish,
          child: Text(_busy ? context.l10n.saving : context.l10n.save),
        ),
      ],
    ),
  );

  /// The name of the theme and, under it, whether it keeps the standards.
  Widget _verdict(BuildContext context) {
    final p = context.palette, moved = _model.findings.length;
    return Semantics(
      button: true,
      child: InkWell(
        key: const ValueKey('studio-standards'),
        customBorder: context.style.shape(context.corner(12)),
        onTap: () => showStandards(context, _model),
        child: Padding(
          padding: context.insets(
            const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _model.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppRow.titleStyle(context),
              ),
              Row(
                spacing: context.space(4),
                children: [
                  Icon(
                    moved == 0 ? AppIcons.shieldCheck : AppIcons.shieldAlert,
                    size: context.iconSize(14),
                    color: moved == 0 ? p.success : p.warning,
                  ),
                  Flexible(
                    child: Text(
                      moved == 0
                          ? inLanguage('Readable', 'خوانا')
                          : inLanguage(
                              '$moved adjusted',
                              appDigits('$moved اصلاح'),
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppRow.subtitleStyle(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// What the picture shows: which page, in which light, and how it was.
  Widget _view(BuildContext context, {required bool scenes}) {
    Widget choice({
      required IconData icon,
      required String label,
      required bool on,
      required VoidCallback onTap,
    }) => IconButton(
      tooltip: label,
      isSelected: on,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: on ? context.palette.soft : null,
        foregroundColor: on ? context.palette.onSoft : null,
      ),
      icon: Icon(icon),
    );
    return Row(
      mainAxisAlignment: scenes
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.center,
      children: [
        if (scenes)
          for (final s in StudioScene.values)
            choice(
              icon: s.icon,
              label: s.label,
              on: s == _scene,
              onTap: () => setState(() => _scene = s),
            ),
        for (final (scope, icon, label) in [
          (
            StudioScope.all,
            AppIcons.arrowLeftRight,
            inLanguage('Light and dark', 'روشن و تیره'),
          ),
          (StudioScope.light, AppIcons.sun, StudioScope.light.label),
          (StudioScope.dark, AppIcons.moon, StudioScope.dark.label),
        ])
          choice(
            icon: icon,
            label: label,
            on: _model.scope == scope,
            onTap: () => _model.scope = scope,
          ),
        choice(
          icon: _before ? AppIcons.eyeOff : AppIcons.eye,
          label: inLanguage('How it was before', 'پیش از تغییر'),
          on: _before,
          onTap: () => setState(() => _before = !_before),
        ),
      ],
    );
  }

  Widget _canvas(StudioScene scene) => StudioCanvas(
    key: ValueKey(scene),
    model: _model,
    scene: scene,
    share: _share,
    onShare: (v) => setState(() => _share = v),
    before: _before,
  );

  // -- Layouts --------------------------------------------------------------

  /// The picture over the tools; the tools have a little more than half.
  Widget _narrow(BuildContext context, BoxConstraints box) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        flex: 12,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 12)),
          child: _canvas(_scene),
        ),
      ),
      Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 0)),
        child: _view(context, scenes: true),
      ),
      Expanded(flex: 11, child: StudioDeck(model: _model)),
    ],
  );

  /// Every page of the picture at once, the tools beside them.
  Widget _wide(BuildContext context, BoxConstraints box) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 8, 8)),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: context.space(16),
                  runSpacing: context.space(16),
                  children: [
                    for (final s in StudioScene.values)
                      SizedBox(width: 372, child: _canvas(s)),
                  ],
                ),
              ),
            ),
            _view(context, scenes: false),
            SizedBox(height: context.space(8)),
          ],
        ),
      ),
      SizedBox(width: 400, child: StudioDeck(model: _model)),
    ],
  );
}
