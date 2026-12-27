import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/customization/app_style.dart';
import '../../design/customization/assistant_theme.dart';
import '../../design/customization/default_theme_packs.dart';
import '../../design/customization/props/shape_props.dart';
import '../../design/customization/theme_pack.dart';
import '../../design/customization/theme_pack_codec.dart';
import '../../design/customization/theme_pack_controller.dart';
import '../../design/theme/app_settings.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import 'card_frame.dart';
import 'governance_cards.dart';

/// What the app looked like before a card changed it, for Undo.
class _Before {
  _Before(this.pack, this.listing, this.botId, this.mode);
  final ThemePack pack;
  final String? listing;
  final String? botId;
  final ThemeMode mode;
}

/// A theme the assistant made or picked. The card shows it, and the person
/// applies it with one tap. Nothing changes the app until then; afterwards
/// Undo puts back exactly what was there, and "Default look" is always on the
/// card, so a theme can never trap anyone in it.
///
/// Props, either:
/// * `theme`: a built-in theme id (`builtin.paper`…) or the id of a theme the
///   person owns, to switch to; or
/// * a brief: `name`, `accent`, optional `description`, `secondary`, `style`,
///   `mode`, and `light` / `dark` maps with `background`, `surface`,
///   `surface_high`. See [AssistantTheme].
class AgUiTheme extends StatefulWidget {
  const AgUiTheme({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  State<AgUiTheme> createState() => _AgUiThemeState();
}

class _AgUiThemeState extends State<AgUiTheme> {
  static final Map<String, _Before> _undo = {};

  AssistantTheme? _made;
  String _error = '';
  bool _busy = false;
  // For a switch to a saved theme: its pack once fetched.
  ThemePack? _fetched;

  String get _target => '${widget.props['theme'] ?? ''}'.trim();
  bool get _isSwitch => _target.isNotEmpty;

  ThemePack? get _builtin {
    if (!_isSwitch) return null;
    final p = DefaultThemePacks.byId(_target);
    return p.id == _target ? p : null;
  }

  @override
  void initState() {
    super.initState();
    if (!_isSwitch) {
      try {
        _made = AssistantTheme.fromBrief(widget.props);
      } on FormatException catch (e) {
        _error = e.message;
      } catch (e) {
        _error = '$e';
      }
    }
  }

  ThemePack? get _pack => _made?.pack ?? _builtin ?? _fetched;

  Future<void> _apply() async {
    final packs = ThemePackScope.maybeOf(context);
    if (packs == null) return;
    final settings = AppSettingsScope.of(context);
    final a = AgUiActions.of(context);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final before = _Before(
        packs.pack,
        packs.listingId,
        packs.themeBotId,
        settings.themeMode,
      );
      var pack = _pack;
      String? botId;
      if (_made != null) {
        // Keep it in the person's themes, so it can be found and reused.
        try {
          final out = await a?.invoke('themes', 'create', {
            'name': _made!.pack.meta.name,
            'description': _made!.pack.meta.description,
            'pack': _made!.pack.encode(),
            'publish': false,
          });
          final id = out is Map ? '${out['theme_id'] ?? ''}' : '';
          if (id.isNotEmpty) botId = id;
        } catch (_) {
          // Offline or an older node: the theme still applies on this device.
        }
      } else if (pack == null && a != null) {
        final out = await a.invoke('themes', 'get', {'theme': _target});
        final raw = out is Map ? '${out['pack_json'] ?? ''}' : '';
        pack = ThemePackCodec.tryDecode(raw);
        botId = _target;
        if (pack == null) {
          throw const FormatException('That theme could not be found.');
        }
        _fetched = pack;
      }
      if (pack == null) throw const FormatException('That theme could not be found.');
      _undo[pack.id] = before;
      await packs.apply(pack, botId: botId);
      final mode = _made?.mode ?? _modeOf(widget.props['mode']);
      if (mode != null) settings.setThemeMode(mode);
    } on FormatException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revert() async {
    final packs = ThemePackScope.maybeOf(context);
    final pack = _pack;
    if (packs == null || pack == null) return;
    final settings = AppSettingsScope.of(context);
    final before = _undo.remove(pack.id);
    setState(() => _busy = true);
    try {
      if (before == null) {
        await packs.applyBuiltin(DefaultThemePacks.defaultPackId);
      } else {
        await packs.apply(
          before.pack,
          listing: before.listing,
          botId: before.botId,
        );
        settings.setThemeMode(before.mode);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _defaultLook() async {
    final packs = ThemePackScope.maybeOf(context);
    if (packs == null) return;
    final settings = AppSettingsScope.of(context);
    setState(() => _busy = true);
    try {
      await packs.applyBuiltin(DefaultThemePacks.defaultPackId);
      settings.setThemeMode(ThemeMode.system);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static ThemeMode? _modeOf(Object? raw) => switch ('$raw'.toLowerCase()) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final packs = ThemePackScope.maybeOf(context);
    final pack = _pack;
    final named = '${widget.props['name'] ?? ''}'.trim();
    final title = pack?.meta.name ?? (named.isEmpty ? 'Theme' : named);
    final desc = pack?.meta.description ?? '${widget.props['description'] ?? ''}';
    return AgUiCard(
      icon: AppIcons.palette,
      title: title,
      subtitle: desc,
      children: [
        if (pack != null) _Preview(pack: pack),
        if (_made?.adjusted == true)
          const AgUiNote(
            'Some colours were adjusted so text stays readable.',
          ),
        if (_error.isNotEmpty) AgUiNote(_error, error: true),
        if (packs == null)
          const AgUiNote('Open this conversation in the app to apply it.')
        else
          ListenableBuilder(
            listenable: packs,
            builder: (context, _) {
              final applied = pack != null && packs.pack.id == pack.id;
              return Wrap(
                spacing: context.space(8),
                runSpacing: context.space(4),
                children: [
                  if (applied) ...[
                    Padding(
                      padding: context.insets(const EdgeInsets.symmetric(vertical: 10)),
                      child: const Text('Applied'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _revert,
                      child: const Text('Undo'),
                    ),
                  ] else
                    FilledButton(
                      onPressed: _busy || (pack == null && _error.isNotEmpty)
                          ? null
                          : _apply,
                      child: const Text('Apply'),
                    ),
                  if (packs.pack.id != DefaultThemePacks.defaultPackId)
                    TextButton(
                      onPressed: _busy ? null : _defaultLook,
                      child: const Text('Default look'),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Two small panels, light and dark, drawn from the pack's own colours.
class _Preview extends StatelessWidget {
  const _Preview({required this.pack});
  final ThemePack pack;

  @override
  Widget build(BuildContext context) {
    Widget panel(Brightness b) {
      final style = ThemeResolver.resolve(pack, b), p = style.palette;
      return Expanded(
        child: Container(
          height: 84,
          padding: context.insets(const EdgeInsets.all(8)),
          decoration: ShapeDecoration(
            color: p.page,
            shape: context.style.shape(style.corner(12), side: BorderSide(color: p.outline)),
          ),
          child: Container(
            padding: context.insets(const EdgeInsets.all(8)),
            decoration: ShapeDecoration(
              color: p.card,
              shape: context.style.shape(style.corner(8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aa',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: context.weight(700),
                    fontSize: context.text.body,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 44,
                  height: 12,
                  decoration: ShapeDecoration(
                    color: p.accent,
                    shape: context.style.shape(
                      math.min(6, style(ShapeProps.button))),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
      child: Row(
        children: [
          panel(Brightness.light),
          SizedBox(width: context.space(8)),
          panel(Brightness.dark),
        ],
      ),
    );
  }
}
