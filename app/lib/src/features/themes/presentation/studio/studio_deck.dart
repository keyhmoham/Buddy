import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/default_theme_packs.dart';
import '../../../../design/customization/design_styles.dart';
import '../../../../design/customization/props/props.dart';
import '../../../../design/customization/theme_pack.dart';
import '../../../../design/customization/theme_ui_spec.dart';
import '../../../../design/theme/pack_switch.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/accent_choices.dart';
import '../../../../design/widgets/app_chip.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/sheet_body.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../domain/studio_part.dart';
import '../../domain/studio_scope.dart';
import '../../domain/theme_dial.dart';
import 'color_form.dart';
import 'feel_pad.dart';
import 'look_card.dart';
import 'prop_editor.dart';
import 'theme_studio_model.dart';

/// The tabs of the studio's tools.
enum StudioTab { feel, colour, style, all }

/// The tools of the studio: a few big ones first, every prop behind the last
/// tab, and the props of one part while that part is chosen. In a bottom sheet
/// what is [above] them scrolls away with them.
class StudioDeck extends StatefulWidget {
  const StudioDeck({super.key, required this.model, this.tab = StudioTab.feel, this.onTab, this.above, this.below});
  final ThemeStudioModel model;
  final StudioTab tab;

  /// The person went to another tab.
  final ValueChanged<StudioTab>? onTab;
  final Widget? above;

  /// Always in reach.
  final Widget? below;

  @override
  State<StudioDeck> createState() => _StudioDeckState();
}

class _StudioDeckState extends State<StudioDeck> {
  ThemeStudioModel get _model => widget.model;
  final _search = TextEditingController();
  late StudioTab _tab = widget.tab;
  PropGroup _group = PropGroup.color;

  @override
  void didUpdateWidget(StudioDeck old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _tab = widget.tab;
  }

  void _pick(StudioTab tab) {
    setState(() => _tab = tab);
    widget.onTab?.call(tab);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final part = _model.part;
    // Tools that scrolled their tabs away start from the top again: the tabs
    // are only in sight there.
    final list = AppSheetScope.inBottomSheetOf(context)
        ? ValueKey<Object>(part ?? _tab)
        : PageStorageKey<Object>(part ?? _tab);
    return SheetBody(
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?widget.above,
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 0)),
            child: part == null
                ? SegmentedTabBar(
                    labels: [
                      inLanguage('Feel', 'حس'),
                      inLanguage('Colour', 'رنگ'),
                      inLanguage('Style', 'سبک'),
                      inLanguage('All', 'همه'),
                    ],
                    selectedIndex: _tab.index,
                    onTap: (i) => _pick(StudioTab.values[i]),
                  )
                : _partTitle(context, part),
          ),
          if (_model.scope != StudioScope.all && (part != null || _tab != StudioTab.all)) _scopeNote(context),
        ],
      ),
      body: ListView(
        key: list,
        padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 24)),
        children: part != null
            ? [_editors(part.props)]
            : switch (_tab) {
                StudioTab.feel => _feel(context),
                StudioTab.colour => _colour(context),
                StudioTab.style => _style(context),
                StudioTab.all => _all(context),
              },
      ),
      bottom: widget.below,
    );
  }

  Widget _partTitle(BuildContext context, StudioPart part) => Row(
    children: [
      Expanded(child: Text(part.label, style: Theme.of(context).textTheme.titleLarge)),
      IconButton(
        key: const ValueKey('studio-part-close'),
        tooltip: inLanguage('Back to the tools', 'برگشت به ابزارها'),
        onPressed: () => _model.part = null,
        icon: const Icon(AppIcons.close),
      ),
    ],
  );

  /// Said as long as a change does not count everywhere.
  Widget _scopeNote(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(20, 4, 16, 0)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            inLanguage('Changes count for: ${_model.scope.label}', 'تغییرها برای: ${_model.scope.label}'),
            style: AppRow.subtitleStyle(context),
          ),
        ),
        TextButton(onPressed: () => _model.scope = StudioScope.all, child: Text(StudioScope.all.label)),
      ],
    ),
  );

  Widget _editors(Iterable<Prop<Object?>> props) => ListCard(
    inset: 0,
    children: [for (final p in props) PropEditor(key: ValueKey(p.path), model: _model, prop: p)],
  );

  // -- Feel -----------------------------------------------------------------

  List<Widget> _feel(BuildContext context) => [
    FeelPad(model: _model),
    for (final dial in [ThemeDial.depth, ThemeDial.glass, ThemeDial.voice, ThemeDial.motion])
      DialSlider(model: _model, dial: dial),
  ];

  // -- Colour ---------------------------------------------------------------

  List<Widget> _colour(BuildContext context) => [
    AccentGrid(options: Accents.all, chosen: _model.accentId, onChosen: _model.useAccent),
    SizedBox(height: context.space(12)),
    Wrap(
      spacing: context.space(8),
      children: [
        AppChip(
          label: inLanguage('Your own colour', 'رنگ دلخواه'),
          icon: AppIcons.palette,
          onTap: () async {
            final picked = await pickColor(context, ColorProps.accent, _model.style.palette.accent);
            if (picked != null) _model.set(ColorProps.accent, picked);
          },
        ),
        AppChip(label: inLanguage('From a picture', 'از یک تصویر'), icon: AppIcons.image, onTap: _fromPicture),
      ],
    ),
    SizedBox(height: context.space(16)),
    _editors([
      ColorProps.recipe,
      if (_model.style(ColorProps.recipe) == PaletteRecipe.mixed) ColorProps.tint,
      ColorProps.page,
      ColorProps.card,
      ColorProps.ink,
      SurfaceProps.avatarFill,
      ColorProps.textContrast,
    ]),
  ];

  Future<void> _fromPicture() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: appL10n.pictures,
          extensions: const ['jpg', 'jpeg', 'png', 'webp'],
          mimeTypes: const ['image/*'],
          uniformTypeIdentifiers: const ['public.image'],
        ),
      ],
    );
    if (file == null) return;
    await _model.useColourOf(MemoryImage(await file.readAsBytes()));
  }

  // -- Style ----------------------------------------------------------------

  List<Widget> _style(BuildContext context) => [
    Text(inLanguage('Start from a whole theme.', 'از یک پوسته‌ی کامل شروع کن.'), style: AppRow.subtitleStyle(context)),
    SizedBox(height: context.space(8)),
    LookGrid(
      children: [
        for (final pack in DefaultThemePacks.all)
          LookCard(
            pack: pack,
            brightness: _model.style.brightness,
            label: context.l10n.dataLoose(pack.meta.name),
            chosen: _model.isAs(pack),
            onTap: () => _model.startFrom(pack),
          ),
      ],
    ),
    SectionTitle(context.l10n.designLanguage),
    Text(
      inLanguage(
        'Takes on only shapes, sizes and spacing. Your colours stay.',
        'فقط شکل‌ها، اندازه‌ها و فاصله‌ها را می‌گیرد. رنگ‌هایت می‌مانند.',
      ),
      style: AppRow.subtitleStyle(context),
    ),
    SizedBox(height: context.space(8)),
    LookGrid(
      children: [
        for (final name in DesignStyles.names)
          LookCard(
            pack: ThemePack(
              meta: _model.draft.meta,
              accent: _model.draft.accent,
              palettes: _model.draft.palettes,
              changes: _model.draft.changes.where((path) => !DesignStyles.isShape(path)).merge(DesignStyles.of(name)),
            ),
            brightness: _model.style.brightness,
            label: DesignStyles.labelOf(name),
            chosen: _model.hasStyle(name),
            onTap: () => _model.useStyle(name),
          ),
      ],
    ),
  ];

  // -- Every prop -----------------------------------------------------------

  List<Widget> _all(BuildContext context) {
    final asked = _search.text.trim().toLowerCase();
    return [
      SoftSearchField(
        key: const ValueKey('studio-search'),
        controller: _search,
        hintText: inLanguage('Find a setting', 'پیدا کردن یک تنظیم'),
        onChanged: (_) => setState(() {}),
      ),
      SizedBox(height: context.space(8)),
      if (asked.isNotEmpty)
        ..._found(context, asked)
      else ...[
        ChoiceChips(
          labels: [for (final g in PropGroup.values) g.label],
          selected: _group.index,
          onSelected: (i) => setState(() => _group = PropGroup.values[i]),
        ),
        ListCard(
          children: [
            SettingsChoiceRow<StudioScope>(
              icon: AppIcons.layers,
              label: inLanguage('Counts for', 'برای'),
              value: _model.scope,
              onChanged: (s) => _model.scope = s,
              choices: [for (final s in StudioScope.values) AppChoice(s, s.label)],
            ),
          ],
        ),
        for (final (name, props) in _sections()) ...[if (name.isNotEmpty) SectionTitle(name), _editors(props)],
        if (_group == PropGroup.layout) ..._places(context),
      ],
    ];
  }

  List<Widget> _found(BuildContext context, String asked) {
    final found = [
      for (final p in Props.all)
        if (p.label.toLowerCase().contains(asked) || p.path.contains(asked)) p,
    ];
    return [
      if (found.isEmpty)
        NothingHere(icon: AppIcons.searchX, title: inLanguage('No such setting', 'چنین تنظیمی نیست'))
      else
        _editors(found),
    ];
  }

  /// The colours are many: first what all of them come from.
  List<(String, List<Prop<Object?>>)> _sections() {
    final props = Props.of(_group).toList();
    if (_group != PropGroup.color) return [('', props)];
    return [
      (
        '',
        [
          for (final p in props)
            if (!ColorProps.roles.contains(p) && !ColorProps.parts.contains(p)) p,
        ],
      ),
      (inLanguage('Each colour', 'تک‌تک رنگ‌ها'), ColorProps.roles),
      (inLanguage('Accent of one place', 'رنگ هر بخش از برنامه'), ColorProps.parts),
    ];
  }

  /// Parts of the app a theme may leave out.
  List<Widget> _places(BuildContext context) => [
    SectionTitle(inLanguage('Shown parts', 'بخش‌های نمایان')),
    ListCard(
      inset: 0,
      children: [
        for (final (slot, name) in [
          (ThemeChromeSlots.workspaceRail, inLanguage('Rail of a workspace', 'ستون کناری فضای کار')),
          (ThemeChromeSlots.workspaceHeader, inLanguage('Bar over a workspace', 'نوار بالای فضای کار')),
          (ThemeChromeSlots.feedAssistant, inLanguage('Assistant on the home page', 'دستیار در صفحه‌ی خانه')),
        ])
          AppRow(
            title: name,
            end: PackSwitch(
              value: !_model.draft.ui.disabled.contains(slot),
              onChanged: (v) => _model.setPage(slot, shown: v),
            ),
          ),
      ],
    ),
  ];
}
