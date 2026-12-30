import 'package:buddy/src/design/customization/app_style.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/widgets/page_app_bar.dart';
import 'package:buddy/src/design/widgets/scroll_edges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _top = Key('top'), _bottom = Key('bottom');

Widget _rows(int n, {bool turned = false}) => ListView(
  reverse: turned,
  padding: EdgeInsets.zero,
  children: [for (var i = 0; i < n; i++) SizedBox(key: ValueKey(i), height: 50, child: Text('$i'))],
);

Widget _edges(Widget child, {int depth = 0}) => ScrollEdges(
  depth: depth,
  top: const SizedBox(key: _top, height: 48),
  bottom: const SizedBox(key: _bottom, height: 48),
  child: child,
);

Future<void> _show(WidgetTester tester, Widget body, {PreferredSizeWidget? bar}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(appBar: bar, body: body),
    ),
  );
  await tester.pumpAndSettle();
}

/// Whether the part that stays with [key] lies on the lifted surface.
bool _lifted(WidgetTester tester, Key key) {
  final box = tester.widget<DecoratedBox>(
    find.ancestor(of: find.byKey(key), matching: find.byType(DecoratedBox)).first,
  );
  final color = (box.decoration as BoxDecoration).color!;
  final surface = tester.element(find.byKey(key)).palette.lifted;
  if (color.a == 0) return false;
  expect(color, surface);
  return true;
}

void main() {
  test('the lifted surface can be told from the page and from a field in every theme', () {
    // Material 3's own surface and surfaceContainer are 1.09 apart in light.
    const least = 1.06;
    for (final pack in DefaultThemePacks.all) {
      for (final light in Brightness.values) {
        final palette = AppTheme.fromPack(pack, light).extension<AppStyle>()!.palette;
        for (final other in [palette.page, palette.field]) {
          expect(contrastRatio(palette.lifted, other), greaterThan(least), reason: '${pack.id} ${light.name}');
        }
      }
    }
  });

  testWidgets('what stays lifts while the list is under it, and goes flat again', (tester) async {
    await _show(tester, _edges(_rows(40)));
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (false, true));

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (true, true));

    await tester.fling(find.byType(ListView), const Offset(0, -9000), 9000);
    await tester.pumpAndSettle();
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (true, false));

    await tester.fling(find.byType(ListView), const Offset(0, 9000), 9000);
    await tester.pumpAndSettle();
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (false, true));
  });

  testWidgets('there is a clear space between what stays and where the list is cut', (tester) async {
    await _show(tester, _edges(_rows(40)));
    final list = tester.getRect(find.byType(ListView));
    expect(list.top - tester.getRect(find.byKey(_top)).bottom, 8);
    expect(tester.getRect(find.byKey(_bottom)).top - list.bottom, 8);
  });

  testWidgets('a short list lifts nothing', (tester) async {
    await _show(tester, _edges(_rows(2)));
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (false, false));
  });

  testWidgets('a chat, which starts at its end, lifts the top first', (tester) async {
    await _show(tester, _edges(_rows(40, turned: true)));
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (true, false));
  });

  testWidgets('a list that makes way for a message leaves it flat', (tester) async {
    await _show(tester, _edges(_rows(40)));
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await _show(tester, _edges(const Center(child: Text('Nothing'))));
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (false, false));
  });

  testWidgets('a row that scrolls sideways is not a list under it', (tester) async {
    await _show(
      tester,
      _edges(
        ListView(
          scrollDirection: Axis.horizontal,
          children: [for (var i = 0; i < 40; i++) SizedBox(width: 90, child: Text('$i'))],
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect((_lifted(tester, _top), _lifted(tester, _bottom)), (false, false));
  });

  testWidgets('the lists in the pages of tabs lift it too', (tester) async {
    await _show(
      tester,
      DefaultTabController(length: 2, child: _edges(TabBarView(children: [_rows(40), _rows(2)]), depth: 1)),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(_lifted(tester, _top), isTrue);
  });

  testWidgets('the bar of a page lifts together with the parts under it', (tester) async {
    await _show(tester, _edges(_rows(40)), bar: PageAppBar(title: const Text('Page')));
    Color bar() => tester
        .widget<Material>(find.descendant(of: find.byType(PageAppBar), matching: find.byType(Material)).first)
        .color!;
    expect(bar().a, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(bar(), tester.element(find.byKey(_top)).palette.lifted);
    expect(_lifted(tester, _top), isTrue);
  });
}
