import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_spacing.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/sheet_body.dart';
import '../../domain/models/reaction_choices.dart';
import 'emoji_catalog.dart';

/// The reactions a chat takes: a row of quick ones, and a button that opens the rest (every
/// emoji with a search where any goes, else exactly the chat's own list).
class ReactionPicker extends StatefulWidget {
  const ReactionPicker({super.key, required this.choices, required this.onPick, this.mine = const {}});

  final Future<ReactionChoices> choices;
  final ValueChanged<String> onPick;

  /// The person's own reactions on the message, shown as picked (tapping one takes it back).
  final Set<String> mine;

  @override
  State<ReactionPicker> createState() => _ReactionPickerState();
}

class _ReactionPickerState extends State<ReactionPicker> {
  bool _expanded = false;
  int _category = 0;
  String _query = '';

  static const _icons = [
    AppIcons.smile,
    AppIcons.hand,
    AppIcons.pawPrint,
    AppIcons.utensils,
    AppIcons.car,
    AppIcons.volleyball,
    AppIcons.lightbulb,
    AppIcons.hash,
    AppIcons.flag,
  ];

  // Parsed on first use, then kept: the catalog never changes.
  static final List<List<(String, String)>> _catalog = [
    for (final block in emojiCatalog)
      [
        for (final line in block.split('\n'))
          if (line.indexOf('\t') case final tab when tab > 0) (line.substring(0, tab), line.substring(tab + 1)),
      ],
  ];

  /// Some old emoji are spelled without the selector that makes them colourful.
  static String _shown(String e) {
    final r = e.runes;
    return r.length == 1 && r.first > 0x2000 && r.first < 0x1F000 ? '$e\uFE0F' : e;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReactionChoices>(
    future: widget.choices,
    builder: (context, snap) {
      final c = snap.data;
      if (c == null) {
        return const SizedBox(
          height: 56,
          child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      }
      if (!c.enabled) {
        return Padding(
          padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
          child: Text(context.l10n.reactionsAreOffHere, textAlign: TextAlign.center),
        );
      }
      return _expanded ? _full(context, c) : _row(context, c);
    },
  );

  Widget _row(BuildContext context, ReactionChoices c) => Row(
    children: [
      for (final e in c.quick) Expanded(child: _button(context, e)),
      if (c.hasMore)
        Expanded(
          child: IconButton(
            key: const ValueKey('react-more'),
            tooltip: context.l10n.moreEmoji,
            onPressed: () => setState(() => _expanded = true),
            icon: const Icon(AppIcons.smilePlus),
          ),
        ),
    ],
  );

  Widget _full(BuildContext context, ReactionChoices c) {
    final scheme = Theme.of(context).colorScheme;
    final List<String> emojis;
    if (!c.any) {
      emojis = c.allowed;
    } else if (_query.isEmpty) {
      emojis = [for (final e in _catalog[_category]) e.$1];
    } else {
      emojis = [
        for (final block in _catalog)
          for (final e in block)
            if (e.$2.contains(_query)) e.$1,
      ];
    }
    final height = (MediaQuery.sizeOf(context).height * .42).clamp(200.0, 340.0);
    return SizedBox(
      height: height,
      child: SheetBody(
        top: Column(
          children: [
            if (c.any) ...[
              TextField(
                key: const ValueKey('react-search'),
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(AppIcons.search),
                  hintText: context.l10n.searchEmojiInEnglish,
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < _icons.length; i++)
                    Expanded(
                      child: InkResponse(
                        key: ValueKey('react-category-$i'),
                        onTap: () => setState(() => _category = i),
                        child: Padding(
                          padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xs)),
                          child: Icon(
                            _icons[i],
                            size: context.iconSize(20),
                            color: i == _category && _query.isEmpty ? scheme.primary : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
        body: GridView.builder(
          // A new list starts at its top.
          key: ValueKey('react-grid-$_category-$_query'),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 52),
          itemCount: emojis.length,
          itemBuilder: (context, i) => _button(context, emojis[i]),
        ),
      ),
    );
  }

  Widget _button(BuildContext context, String e) {
    final picked = widget.mine.any((m) => ReactionChoices.bare(m) == ReactionChoices.bare(e));
    return Semantics(
      button: true,
      label: picked ? context.l10n.removeReaction(e) : context.l10n.react(e),
      child: InkResponse(
        key: ValueKey('react-$e'),
        radius: 26,
        onTap: () => widget.onPick(e),
        child: Container(
          height: 46,
          margin: context.insets(const EdgeInsets.all(2)),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: picked
                ? Theme.of(context).colorScheme.primary.withValues(alpha: .2)
                : context.surfaceColor(SurfaceRole.inset),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_shown(e), style: TextStyle(fontSize: context.text.title)),
          ),
        ),
      ),
    );
  }
}
