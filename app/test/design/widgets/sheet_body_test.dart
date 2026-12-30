// What stands around a list must not take the sheet from it: on a phone the
// top scrolls away, and the sheet ends above the keyboard.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/widgets/adaptive_sheet.dart';
import 'package:tooti/src/design/widgets/app_sheet.dart';
import 'package:tooti/src/design/widgets/overlay_panels.dart';
import 'package:tooti/src/design/widgets/scroll_edges.dart';
import 'package:tooti/src/design/widgets/sheet_body.dart';

const _phone = Size(360, 640);
const _keyboard = 280.0;

final _top = find.byKey(const ValueKey('top'));
final _bottom = find.byKey(const ValueKey('bottom'));

Widget _body({int rows = 40, bool message = false}) => SheetBody(
  top: const SizedBox(key: ValueKey('top'), height: 300, child: TextField()),
  body: message
      ? const Center(child: Text('Nothing here'))
      : ListView.builder(
          itemCount: rows,
          itemBuilder: (_, i) => SizedBox(height: 48, child: Text('Row $i')),
        ),
  bottom: const SizedBox(key: ValueKey('bottom'), height: 56, child: Text('Send')),
);

Future<void> _open(WidgetTester tester, Size size, Future<void> Function(BuildContext context) open) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => open(context), child: const Text('Open')),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('in a sheet the top scrolls away, then the list, and the button stays', (tester) async {
    await _open(tester, _phone, (c) => showFloatingPanel(c, _body()));
    expect(_top.hitTestable(), findsOneWidget);

    // From the top itself, which a finger has to be able to move.
    await tester.dragFrom(tester.getCenter(_top), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(_top.hitTestable(), findsNothing);
    expect(find.text('Row 0'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, -500), 6000);
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, -500), 6000);
    await tester.pumpAndSettle();
    expect(find.text('Row 39').hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(_bottom).dy, _phone.height);

    // Back down: the list, the top, and then the sheet itself.
    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(ListView), const Offset(0, 500), 6000);
      await tester.pumpAndSettle();
      if (_top.evaluate().isEmpty) break;
    }
    await tester.flingFrom(const Offset(180, 200), const Offset(0, 400), 3000);
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(180, 400), const Offset(0, 230), 3000);
    await tester.pumpAndSettle();
    expect(_top, findsNothing, reason: 'pulled down from its content, the sheet closes');
  });

  testWidgets('content that fits leaves the top where it is', (tester) async {
    for (final body in [_body(rows: 1), _body(message: true)]) {
      await _open(tester, const Size(360, 760), (c) => showFloatingPanel(c, body));
      final before = tester.getTopLeft(_top);
      await tester.dragFrom(const Offset(180, 600), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_top), before);
      Navigator.of(tester.element(_top)).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the top goes only as far as the last row needs', (tester) async {
    await _open(tester, const Size(360, 760), (c) => showFloatingPanel(c, _body(rows: 10)));
    await tester.dragFrom(const Offset(180, 600), const Offset(0, -500));
    await tester.pumpAndSettle();
    final cut = tester.getTopLeft(_bottom).dy - ScrollEdges.gap(tester.element(_bottom));
    expect(tester.getBottomLeft(find.text('Row 9')).dy, moreOrLessEquals(cut, epsilon: 1));
    expect(_top.hitTestable(at: const Alignment(0, .9)), findsOneWidget);
  });

  testWidgets('in a docked panel the top stays', (tester) async {
    await _open(tester, const Size(1280, 700), (c) => showFloatingPanel(c, _body()));
    final before = tester.getTopLeft(_top);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_top), before);
    expect(find.byType(NestedScrollView), findsNothing);
  });

  testWidgets('a sheet ends above the keyboard, also at two thirds', (tester) async {
    await _open(tester, _phone, (c) => showAppSheet<void>(c, _body(), heightFactor: kSheetDetent, fullScreen: false));
    expect(tester.getBottomLeft(_bottom).dy, _phone.height);
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(_bottom).dy, _phone.height - _keyboard);
    expect(tester.getSize(find.byType(NestedScrollView)).height, greaterThan(200));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(_bottom).dy, _phone.height);
  });

  testWidgets('a short sheet rises with the keyboard and stays short', (tester) async {
    await _open(
      tester,
      _phone,
      (c) => showAppSheet<void>(c, const SizedBox(key: ValueKey('bottom'), height: 200, child: TextField())),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(_bottom).dy, _phone.height - _keyboard);
    expect(tester.getSize(_bottom).height, 200);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_bottom).dy, _phone.height - 200, reason: 'it hugs its content again');
  });

  testWidgets('content that makes room for the keyboard itself keeps doing so', (tester) async {
    late double seen;
    await _open(
      tester,
      _phone,
      (c) => showAppSheet<void>(
        c,
        Builder(
          builder: (context) {
            seen = MediaQuery.viewInsetsOf(context).bottom;
            return const SizedBox.expand(key: ValueKey('bottom'));
          },
        ),
        heightFactor: 1,
        aboveKeyboard: false,
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await tester.pumpAndSettle();
    expect(seen, _keyboard);
    expect(tester.getBottomLeft(_bottom).dy, _phone.height);
  });
}
