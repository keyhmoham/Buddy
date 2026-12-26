import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/customization/default_theme_packs.dart';
import '../../../design/tokens/design_language.dart';
import '../../../design/customization/shell_layout.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import 'theme_studio_parts.dart';
import '../../../design/tokens/control_recipe.dart';
import '../../../design/theme/pack_switch.dart';

Future<void> showThemeStudio(
  BuildContext context,
  AppDependencies dependencies,
) =>
    showFloatingPanel(
      context,
      ThemeStudioScreen(dependencies: dependencies),
      maxWidth: 880,
    );

/// Professional theme authoring: design-language presets, live control
/// preview, structured recipe tweaks, and advanced JSON for full packs.
class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _json;
  late final TabController _tabs;
  ThemePack _draft = DefaultThemePacks.paper;
  String _baseId = DefaultThemePacks.paperId;
  String? _error;
  bool _busy = false;
  bool _publish = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _name = TextEditingController(text: context.l10n.myTheme);
    _description = TextEditingController(text: _draft.meta.description);
    _json = TextEditingController(text: _encode(_draft));
  }

  @override
  void dispose() {
    _tabs.dispose();
    _name.dispose();
    _description.dispose();
    _json.dispose();
    super.dispose();
  }

  String _encode(ThemePack pack) =>
      const JsonEncoder.withIndent('  ').convert(pack.toJson());

  void _setDraft(ThemePack pack, {bool syncJson = true}) {
    setState(() {
      _draft = pack;
      _error = null;
      if (syncJson) _json.text = _encode(pack);
    });
  }

  void _loadBase(String id) {
    final pack = DefaultThemePacks.byId(id);
    _baseId = id;
    _description.text = pack.meta.description;
    _setDraft(pack.copyWith(
      meta: ThemePackMeta(
        id: 'user.${DateTime.now().millisecondsSinceEpoch}',
        name: _name.text.trim().isEmpty ? pack.meta.name : _name.text.trim(),
        description: _description.text.trim(),
        author: 'you',
        previewColors: pack.meta.previewColors,
      ),
    ));
  }

  void _applyLanguage(DesignLanguage language) {
    final tokens = _draft.tokens;
    // Align key radii with the language so Material/Fluent/Neo-brutal read
    // correctly without forcing authors to hand-edit every token.
    final cardR = language.card.radius;
    final controlR = language.input.radius;
    final fabR = language.fab.radius;
    ThemeTokens align(ThemeTokens t) => ThemeTokens(
          accent: t.accent,
          secondaryAccent: t.secondaryAccent,
          scaffold: t.scaffold,
          surface: t.surface,
          surfaceHigh: t.surfaceHigh,
          inputFill: t.inputFill,
          success: t.success,
          warning: t.warning,
          danger: t.danger,
          cardAlpha: language.card.fill == FillKind.glass ? t.cardAlpha : 0.98,
          overlayAlpha:
              language.sheet.fill == FillKind.glass ? t.overlayAlpha : 0.98,
          blurSigma: language.card.fill == FillKind.glass ? t.blurSigma : 0,
          barrier: t.barrier,
          radiusCard: cardR,
          radiusInner: language.panelHeader.radius,
          radiusControl: controlR,
          radiusFab: fabR.clamp(0, 999),
          radiusFabSmall: fabR.clamp(0, 999) * .75,
          radiusFabLarge: fabR.clamp(0, 999) == 999 ? 999 : fabR * 1.4,
          density: language.id == DesignLanguage.denseModern ||
                  language.id == DesignLanguage.fluent
              ? -1
              : t.density,
          spacingScale: t.spacingScale,
          titleWeight: t.titleWeight,
          labelWeight: t.labelWeight,
          letterSpacingDisplay: t.letterSpacingDisplay,
          letterSpacingTitle: t.letterSpacingTitle,
          fontFamily: t.fontFamily,
          motionScale: t.motionScale,
          reduceMotion: t.reduceMotion,
          fabMistAlpha: t.fabMistAlpha,
          navHeight: language.controlHeight + 18,
        );
    _setDraft(_draft.copyWith(
      language: language,
      tokens: ThemeTokenSet(
        light: align(tokens.light),
        dark: align(tokens.dark),
      ),
    ));
  }

  ThemePack? _namedDraft() {
    final err = _draft.validate();
    if (err != null) {
      setState(() => _error = err);
      return null;
    }
    return _draft.copyWith(
      meta: ThemePackMeta(
        id: _draft.meta.id.startsWith('builtin.')
            ? 'user.${DateTime.now().millisecondsSinceEpoch}'
            : _draft.meta.id,
        name: _name.text.trim().isEmpty ? _draft.meta.name : _name.text.trim(),
        description: _description.text.trim(),
        author: _draft.meta.author.isEmpty ? 'you' : _draft.meta.author,
        previewColors: _draft.meta.previewColors,
      ),
    );
  }

  Future<void> _preview() async {
    final pack = _namedDraft();
    if (pack == null) return;
    await ThemePackScope.of(context).apply(pack);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              context.l10n.preview2(pack.language.label, context.l10n.dataLoose(pack.meta.name)))),
    );
  }

  Future<void> _save() async {
    // If Advanced JSON is open, prefer its contents.
    if (_tabs.index == 2) {
      try {
        final parsed = ThemePack.decode(_json.text);
        final err = parsed.validate();
        if (err != null) {
          setState(() => _error = err);
          return;
        }
        _draft = parsed;
      } catch (e) {
        setState(() => _error = e.toString());
        return;
      }
    }
    final pack = _namedDraft();
    if (pack == null) return;
    setState(() => _busy = true);
    try {
      final created = await widget.dependencies.service.createTheme(
        name: pack.meta.name,
        description: pack.meta.description,
        packJson: pack.encode(),
        publish: _publish,
      );
      await ThemePackScope.of(context).apply(
        pack,
        listing: created.listingId,
        botId: created.themeId,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _syncJsonIntoDraft() {
    try {
      final parsed = ThemePack.decode(_json.text);
      final err = parsed.validate();
      if (err != null) {
        setState(() => _error = err);
        return;
      }
      _setDraft(parsed, syncJson: false);
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                SkyIconBadge(
                  icon: AppIcons.pencilRuler,
                  accent: scheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.themeStudio,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        context.l10n.designLanguagesControlRecipesShellLayout,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SegmentedChoice<int>(
              choices: {
                0: context.l10n.language,
                1: context.l10n.controls,
                2: 'JSON',
              },
              value: _tabs.index,
              onChanged: (v) {
                _tabs.index = v;
                setState(() {});
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                AppFieldLabel(context.l10n.name),
                TextField(controller: _name),
                const SizedBox(height: AppSpacing.sm),
                AppFieldLabel(context.l10n.description),
                TextField(controller: _description, maxLines: 2),
                const SizedBox(height: AppSpacing.md),
                if (_tabs.index == 0) ..._languageTab(scheme),
                if (_tabs.index == 1) ..._controlsTab(scheme),
                if (_tabs.index == 2) ..._jsonTab(scheme),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.l10n.publishToStore),
                  subtitle: Text(context.l10n.submitForMarketplaceReview),
                  trailing: PackSwitch(
                    value: _publish,
                    onChanged: (v) => setState(() => _publish = v),
                  ),
                  onTap: () => setState(() => _publish = !_publish),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _busy ? null : _preview,
                      child: Text(context.l10n.previewOnDevice),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? context.l10n.saving : context.l10n.saveTheme),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _languageTab(ColorScheme scheme) => [
        AppFieldLabel(context.l10n.startFromBuiltin),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final pack in DefaultThemePacks.all)
              ChoiceChip(
                label: Text(context.l10n.dataLoose(pack.meta.name)),
                selected: _baseId == pack.id,
                onSelected: (_) => _loadBase(pack.id),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppFieldLabel(context.l10n.designLanguage),
        Text(
          context.l10n.presetsReshapeButtonsChipsInputsCards,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final lang in DesignLanguage.presets)
              FilterChip(
                label: Text(lang.label),
                selected: _draft.language.id == lang.id,
                onSelected: (_) => _applyLanguage(lang),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppFieldLabel(context.l10n.partColours),
        Text(
          context.l10n.byDefaultOneSettingsAccentColours,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.unifiedAccent),
          subtitle: Text(
            _draft.parts.unified
                ? context.l10n.allColouredPartsShareTheSelected
                : context.l10n.perPartOverridesAreActive,
          ),
          trailing: PackSwitch(
            value: _draft.parts.unified,
            onChanged: (v) => _setDraft(
              _draft.copyWith(
                parts: _draft.parts.copyWith(
                  unified: v,
                  overrides: v ? const {} : _draft.parts.overrides,
                ),
              ),
            ),
          ),
          onTap: () => _setDraft(
            _draft.copyWith(
              parts: _draft.parts.copyWith(
                unified: !_draft.parts.unified,
                overrides: !_draft.parts.unified
                    ? const {}
                    : _draft.parts.overrides,
              ),
            ),
          ),
        ),
        if (!_draft.parts.unified) ...[
          const SizedBox(height: AppSpacing.sm),
          for (final part in ThemePartId.values)
            PartAccentRow(
              part: part,
              color: _draft.parts.overrides[part]?.accent,
              fallback: _draft.defaultPalette.accent,
              onChanged: (color) {
                final next = Map<ThemePartId, ThemePartColor>.from(
                  _draft.parts.overrides,
                );
                if (color == null) {
                  next.remove(part);
                } else {
                  next[part] = ThemePartColor(accent: color);
                }
                _setDraft(
                  _draft.copyWith(
                    parts: _draft.parts.copyWith(
                      unified: false,
                      overrides: next,
                    ),
                  ),
                );
              },
            ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppFieldLabel(context.l10n.uiComposition),
        Text(
          context.l10n.disableBuiltInShellChromeSlots,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SoftCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.disabledSlots,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final slot in [
                    ...FeatureSlots.known,
                    ...ThemeChromeSlots.known,
                  ])
                    FilterChip(
                      label: Text(slot),
                      selected: _draft.ui.disabled.contains(slot),
                      onSelected: (on) {
                        final next = {..._draft.ui.disabled};
                        if (on) {
                          next.add(slot);
                        } else {
                          next.remove(slot);
                        }
                        _setDraft(
                          _draft.copyWith(
                            ui: _draft.ui.copyWith(disabled: next),
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                context.l10n.elpianPanelOnHomeYouExample,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              PackSwitch(
                value: _draft.ui.surfaces.containsKey(FeatureSlots.homeYou),
                onChanged: (on) {
                  final surfaces =
                      Map<String, ThemeSurfaceSpec>.from(_draft.ui.surfaces);
                  if (on) {
                    surfaces[FeatureSlots.homeYou] = const ThemeSurfaceSpec(
                      slot: FeatureSlots.homeYou,
                      mode: ThemeSurfaceMode.after,
                      elpian: ThemeElpianSource(
                        inline: {
                          'type': 'Container',
                          'props': {
                            'className': 'panel-card',
                            'padding': 12,
                          },
                          'children': [
                            {
                              'type': 'Text',
                              'props': {
                                'text': 'Theme Elpian panel',
                                'className': 'primary',
                              },
                            },
                          ],
                        },
                      ),
                    );
                  } else {
                    surfaces.remove(FeatureSlots.homeYou);
                  }
                  _setDraft(
                    _draft.copyWith(ui: _draft.ui.copyWith(surfaces: surfaces)),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppFieldLabel(context.l10n.livePreview2),
        LanguagePreview(pack: _draft),
      ];

  List<Widget> _controlsTab(ColorScheme scheme) => [
        AppFieldLabel(context.l10n.buttonRecipe),
        RecipeEditor(
          recipe: _draft.language.button,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              button: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.md),
        AppFieldLabel(context.l10n.cardRecipe),
        RecipeEditor(
          recipe: _draft.language.card,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              card: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.md),
        AppFieldLabel(context.l10n.toggleRecipe),
        RecipeEditor(
          recipe: _draft.language.toggle,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              toggle: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.md),
        AppFieldLabel(context.l10n.fabRecipe),
        RecipeEditor(
          recipe: _draft.language.fab,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              fab: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.md),
        AppFieldLabel(context.l10n.inputRecipe),
        RecipeEditor(
          recipe: _draft.language.input,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              input: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.md),
        AppFieldLabel(context.l10n.chatBubbleRecipe),
        RecipeEditor(
          recipe: _draft.language.chatBubble,
          onChanged: (r) => _setDraft(_draft.copyWith(
            language: _draft.language.copyWith(
              id: DesignLanguage.custom,
              label: context.l10n.custom,
              chatBubble: r,
            ),
          )),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.l10n.tipUseTheJsonTabFor,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.lg),
        LanguagePreview(pack: _draft),
      ];

  List<Widget> _jsonTab(ColorScheme scheme) => [
        AppFieldLabel(context.l10n.decillionThemeV1Json),
        TextField(
          controller: _json,
          maxLines: 18,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: AppText.small,
            height: 1.35,
          ),
          onChanged: (_) {},
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _syncJsonIntoDraft,
            icon: const Icon(AppIcons.refreshCw),
            label: Text(context.l10n.applyJsonToDraft),
          ),
        ),
      ];
}

