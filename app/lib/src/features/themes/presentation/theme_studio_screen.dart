import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/customization/design_styles.dart';
import '../../../design/customization/props/props.dart';
import '../../../design/customization/theme_changes.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/standards/guard.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../shared/app_dependencies.dart';
import 'prop_editor.dart';
import 'theme_preview.dart';
import 'theme_studio_model.dart';

Future<void> showThemeStudio(
  BuildContext context,
  AppDependencies dependencies,
) => showFloatingPanel(
  context,
  ThemeStudioScreen(dependencies: dependencies),
  maxWidth: 1040,
);

enum _Step { start, design, parts, file }

/// Makes a theme: what to start from, then every prop of the design with what
/// the standards allow for it, then the parts it leaves out, and its file.
class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen> {
  ThemeStudioModel? _made;
  ThemeStudioModel get _model => _made!;

  final _name = TextEditingController();
  final _description = TextEditingController();
  final _json = TextEditingController();
  _Step _step = _Step.start;
  PropGroup _group = PropGroup.color;
  bool _busy = false;
  bool _publish = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_made != null) return;
    _name.text = context.l10n.myTheme;
    _made = ThemeStudioModel(
      name: _name.text,
      brightness: Theme.of(context).brightness,
    );
    _description.text = _model.description;
  }

  @override
  void dispose() {
    _made?.dispose();
    _name.dispose();
    _description.dispose();
    _json.dispose();
    super.dispose();
  }

  void _open(_Step step) => setState(() {
    _step = step;
    if (step == _Step.file) _json.text = _model.json;
  });

  /// With the file open, what is written there is the theme.
  bool _readFile() => _step != _Step.file || _model.loadJson(_json.text);

  Future<void> _tryOn() async {
    if (!_readFile()) return;
    final pack = _model.finished();
    if (pack == null) return;
    await ThemePackScope.of(context).apply(pack);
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
  }

  Future<void> _save() async {
    if (!_readFile()) return;
    final pack = _model.finished();
    if (pack == null) return;
    setState(() => _busy = true);
    try {
      final created = await widget.dependencies.service.createTheme(
        name: pack.meta.name,
        description: pack.meta.description,
        packJson: pack.encode(),
        publish: _publish,
      );
      if (!mounted) return;
      await ThemePackScope.of(
        context,
      ).apply(pack, listing: created.listingId, botId: created.themeId);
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
          final gutter = context.metrics.gutter;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: SegmentedChoice<_Step>(
                  choices: {
                    _Step.start: inLanguage('Start', 'شروع'),
                    _Step.design: inLanguage('Design', 'طراحی'),
                    _Step.parts: inLanguage('Parts', 'بخش‌ها'),
                    _Step.file: inLanguage('File', 'فایل'),
                  },
                  value: _step,
                  onChanged: _open,
                ),
              ),
              SizedBox(height: context.space(12)),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, context.space(24)),
                        children: [
                          ...switch (_step) {
                            _Step.start => _start(context),
                            _Step.design => _design(context),
                            _Step.parts => _parts(context),
                            _Step.file => _file(context),
                          },
                          if (!wide && _step != _Step.file) ...[
                            SectionTitle(context.l10n.livePreview2),
                            _preview(),
                          ],
                        ],
                      ),
                    ),
                    if (wide)
                      SizedBox(
                        width: 360,
                        child: SingleChildScrollView(
                          padding: EdgeInsetsDirectional.only(
                            end: gutter,
                            bottom: context.space(24),
                          ),
                          child: _preview(),
                        ),
                      ),
                  ],
                ),
              ),
              _footer(context),
            ],
          );
        },
      ),
    ),
  );

  Widget _header(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 8, 8)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.themeStudio,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                inLanguage(
                  'Change any part of the design. The standards keep it '
                      'readable and easy to use.',
                  'هر بخش از طراحی را تغییر بده. استانداردها آن را خوانا و '
                      'راحت نگه می‌دارند.',
                ),
                style: AppRow.subtitleStyle(context),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.l10n.close,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close),
        ),
      ],
    ),
  );

  Widget _preview() => ThemePreview(
    pack: _model.draft,
    brightness: _model.scope.brightness ?? _model.brightness,
    window: _model.scope.window ?? WindowKind.phone,
  );

  Widget _footer(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_model.error case final error?)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Text(error, style: TextStyle(color: context.palette.danger)),
          ),
        Wrap(
          spacing: context.space(8),
          runSpacing: context.space(8),
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _busy ? null : _tryOn,
              child: Text(context.l10n.previewOnDevice),
            ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? context.l10n.saving : context.l10n.saveTheme),
            ),
          ],
        ),
      ],
    ),
  );

  // -- Steps ----------------------------------------------------------------

  List<Widget> _start(BuildContext context) => [
    AppFieldLabel(context.l10n.name),
    TextField(controller: _name, onChanged: (v) => _model.name = v),
    SizedBox(height: context.space(8)),
    AppFieldLabel(context.l10n.description),
    TextField(
      controller: _description,
      maxLines: 2,
      onChanged: (v) => _model.description = v,
    ),
    SectionTitle(context.l10n.startFromBuiltin),
    _Choices(
      choices: {
        for (final pack in DefaultThemePacks.all)
          pack.id: context.l10n.dataLoose(pack.meta.name),
      },
      chosen: _model.baseId,
      onChosen: (id) {
        _model.startFrom(DefaultThemePacks.byId(id));
        _description.text = _model.description;
      },
    ),
    SectionTitle(context.l10n.designLanguage),
    Text(
      inLanguage(
        'Takes on the shapes, sizes and spacing of a known design language. '
            'Your colours stay.',
        'شکل‌ها، اندازه‌ها و فاصله‌های یک زبان طراحی شناخته‌شده را می‌گیرد. '
            'رنگ‌ها همان می‌مانند.',
      ),
      style: AppRow.subtitleStyle(context),
    ),
    SizedBox(height: context.space(8)),
    _Choices(
      choices: {
        for (final name in DesignStyles.names) name: DesignStyles.labelOf(name),
      },
      onChosen: _model.useStyle,
    ),
    SizedBox(height: context.space(16)),
    ListCard(
      children: [
        AppRow(
          title: context.l10n.publishToStore,
          subtitle: Text(
            context.l10n.submitForMarketplaceReview,
            style: AppRow.subtitleStyle(context),
          ),
          end: PackSwitch(
            value: _publish,
            onChanged: (v) => setState(() => _publish = v),
          ),
          onTap: () => setState(() => _publish = !_publish),
        ),
      ],
    ),
  ];

  List<Widget> _design(BuildContext context) {
    final props = Props.of(_group).toList();
    // The colours are many: first what all of them come from.
    final sections = _group == PropGroup.color
        ? {
            '': [
              for (final p in props)
                if (!ColorProps.roles.contains(p) &&
                    !ColorProps.parts.contains(p))
                  p,
            ],
            inLanguage('Each colour', 'تک‌تک رنگ‌ها'): ColorProps.roles,
            inLanguage(
              'Accent of one place',
              'رنگ هر بخش از برنامه',
            ): ColorProps.parts,
          }
        : {'': props};
    return [
      _Choices(
        choices: {for (final g in PropGroup.values) g: g.label},
        chosen: _group,
        onChosen: (g) => setState(() => _group = g),
      ),
      SizedBox(height: context.space(8)),
      Row(
        children: [
          Expanded(
            child: Text(
              inLanguage('Counts for', 'برای'),
              style: AppRow.subtitleStyle(context),
            ),
          ),
          DropdownButton<StudioScope>(
            value: _model.scope,
            onChanged: (s) => _model.scope = s ?? StudioScope.all,
            items: [
              for (final s in StudioScope.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
          ),
        ],
      ),
      for (final MapEntry(key: name, value: props) in sections.entries) ...[
        if (name.isNotEmpty) SectionTitle(name),
        ListCard(
          inset: 0,
          children: [
            for (final p in props)
              PropEditor(key: ValueKey(p.path), model: _model, prop: p),
          ],
        ),
      ],
      if (_model.findings.isNotEmpty) ...[
        SectionTitle(
          inLanguage(
            'Changed to keep the standards',
            'برای رعایت استانداردها تغییر کرد',
          ),
        ),
        ListCard(
          inset: 0,
          children: [for (final f in _model.findings) _FindingRow(f)],
        ),
      ],
    ];
  }

  List<Widget> _parts(BuildContext context) => [
    Text(
      inLanguage(
        'Parts of the app this theme leaves out. A theme can also draw them '
            'itself, or add pages of its own, in its file.',
        'بخش‌هایی از برنامه که این تم نشان نمی‌دهد. تم می‌تواند در فایلش آن‌ها '
            'را خودش بکشد یا صفحه‌های تازه اضافه کند.',
      ),
      style: AppRow.subtitleStyle(context),
    ),
    SizedBox(height: context.space(8)),
    ListCard(
      inset: 0,
      children: [
        for (final (slot, name) in [
          (
            ThemeChromeSlots.workspaceRail,
            inLanguage('Rail of a workspace', 'ستون کناری فضای کار'),
          ),
          (
            ThemeChromeSlots.workspaceHeader,
            inLanguage('Bar over a workspace', 'نوار بالای فضای کار'),
          ),
          (
            ThemeChromeSlots.feedAssistant,
            inLanguage('Assistant on the home page', 'دستیار در صفحه‌ی خانه'),
          ),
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

  List<Widget> _file(BuildContext context) => [
    Text(
      inLanguage(
        'This is the whole theme. A change counts once you use it.',
        'این همه‌ی تم است. هر تغییر بعد از اعمال حساب می‌شود.',
      ),
      style: AppRow.subtitleStyle(context),
    ),
    SizedBox(height: context.space(8)),
    TextField(
      controller: _json,
      maxLines: 18,
      textDirection: TextDirection.ltr,
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: context.text.small,
        height: 1.35,
      ),
    ),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => _model.loadJson(_json.text),
        icon: const Icon(AppIcons.refreshCw),
        label: Text(context.l10n.applyJsonToDraft),
      ),
    ),
  ];
}

class _Choices<T> extends StatelessWidget {
  const _Choices({required this.choices, required this.onChosen, this.chosen});
  final Map<T, String> choices;
  final T? chosen;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: context.space(8),
    runSpacing: context.space(4),
    children: [
      for (final e in choices.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: e.key == chosen,
          onSelected: (_) => onChosen(e.key),
        ),
    ],
  );
}

/// What the theme asked for, what it got, and why.
class _FindingRow extends StatelessWidget {
  const _FindingRow(this.finding);
  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final prop = Props.byPath[finding.name];
    return AppRow(
      title: prop?.label ?? finding.name,
      titleLines: 2,
      subtitle: Text(
        finding.why,
        textDirection: TextDirection.ltr,
        style: AppRow.subtitleStyle(context),
      ),
      end: prop == null ? null : const Icon(AppIcons.info),
      onTap: prop == null ? null : () => showStandard(context, prop),
    );
  }
}
