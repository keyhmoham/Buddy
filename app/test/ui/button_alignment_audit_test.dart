import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every standard button, under every built-in theme pack in light and dark,
/// in LTR and RTL: its icon must sit in the middle of the button, both ways.
void main() {
  final buttons = <String, Widget Function(Widget icon, String label)>{
    'IconButton': (i, l) => IconButton(onPressed: () {}, icon: i),
    'IconButton.filled': (i, l) => IconButton.filled(onPressed: () {}, icon: i),
    'IconButton.filledTonal': (i, l) =>
        IconButton.filledTonal(onPressed: () {}, icon: i),
    'IconButton.outlined': (i, l) =>
        IconButton.outlined(onPressed: () {}, icon: i),
    'IconButton compact': (i, l) => IconButton(
      onPressed: () {},
      icon: i,
      visualDensity: VisualDensity.compact,
    ),
    'FloatingActionButton': (i, l) =>
        FloatingActionButton(onPressed: () {}, child: i),
    'FloatingActionButton.small': (i, l) =>
        FloatingActionButton.small(onPressed: () {}, child: i),
  };

  // Buttons with a label (and an icon): content must be centred vertically,
  // and the whole icon + label group horizontally.
  final labelled = <String, Widget Function(bool withIcon)>{
    'FilledButton': (w) => w
        ? FilledButton.icon(
            onPressed: () {},
            icon: const Icon(AppIcons.search, key: ValueKey('i')),
            label: const Text('Label', key: ValueKey('t')),
          )
        : FilledButton(onPressed: () {}, child: const Text('Label', key: ValueKey('t'))),
    'FilledButton.tonal': (w) => w
        ? FilledButton.tonalIcon(
            onPressed: () {},
            icon: const Icon(AppIcons.search, key: ValueKey('i')),
            label: const Text('Label', key: ValueKey('t')),
          )
        : FilledButton.tonal(onPressed: () {}, child: const Text('Label', key: ValueKey('t'))),
    'OutlinedButton': (w) => w
        ? OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(AppIcons.search, key: ValueKey('i')),
            label: const Text('Label', key: ValueKey('t')),
          )
        : OutlinedButton(onPressed: () {}, child: const Text('Label', key: ValueKey('t'))),
    'TextButton': (w) => w
        ? TextButton.icon(
            onPressed: () {},
            icon: const Icon(AppIcons.search, key: ValueKey('i')),
            label: const Text('Label', key: ValueKey('t')),
          )
        : TextButton(onPressed: () {}, child: const Text('Label', key: ValueKey('t'))),
  };

  for (final pack in DefaultThemePacks.all) {
    for (final dark in [false, true]) {
      for (final rtl in [false, true]) {
        testWidgets('${pack.id} ${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'}', (
          tester,
        ) async {
          final theme = dark
              ? AppTheme.fromPack(pack, Brightness.dark, accent: const Color(0xFF14B8A6))
              : AppTheme.fromPack(pack, Brightness.light, accent: const Color(0xFF14B8A6));
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Scaffold(
                  body: Center(
                    child: Wrap(
                      spacing: 20,
                      runSpacing: 20,
                      children: [
                        for (final e in labelled.entries)
                          for (final w in [false, true])
                            KeyedSubtree(
                              key: ValueKey('${e.key} $w'),
                              child: e.value(w),
                            ),
                        for (final e in buttons.entries)
                          KeyedSubtree(
                            key: ValueKey(e.key),
                            child: e.value(
                              const Icon(AppIcons.search, key: ValueKey('i')),
                              'Label',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final bad = <String>[];
          for (final name in buttons.keys) {
            final root = find.byKey(ValueKey(name));
            final box = tester.getRect(root);
            final icon = tester.getRect(
              find.descendant(of: root, matching: find.byKey(const ValueKey('i'))),
            );
            final dx = (icon.center.dx - box.center.dx).abs();
            final dy = (icon.center.dy - box.center.dy).abs();
            if (dx > .6 || dy > .6) {
              bad.add('$name: off by ($dx, $dy) in $box, icon $icon');
            }
          }
          for (final e in labelled.entries) {
            for (final w in [false, true]) {
              final root = find.byKey(ValueKey('${e.key} $w'));
              final box = tester.getRect(root);
              final text = tester.getRect(
                find.descendant(of: root, matching: find.byKey(const ValueKey('t'))),
              );
              var content = text;
              if (w) {
                content = text.expandToInclude(
                  tester.getRect(
                    find.descendant(of: root, matching: find.byKey(const ValueKey('i'))),
                  ),
                );
              }
              final dx = (content.center.dx - box.center.dx).abs();
              final dy = (text.center.dy - box.center.dy).abs();
              if (dx > 2.5 || dy > .6) {
                bad.add('${e.key} icon=$w: off by ($dx, $dy) in $box, content $content');
              }
            }
          }
          expect(bad, isEmpty);
        });
      }
    }
  }
}
