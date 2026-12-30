import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/theme/app_theme.dart';
import 'package:tooti/src/design/widgets/adaptive_sheet.dart';
import 'package:tooti/src/design/widgets/app_sheet.dart';
import 'package:tooti/src/design/widgets/glass_surface.dart';

const _screen = Size(400, 900);

Future<void> _open(WidgetTester tester, Widget content) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(onPressed: () => showAppSheet<void>(context, content), child: const Text('Open')),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Finder get _handle => find.byKey(const ValueKey('app-sheet-handle'));
Finder get _sheet => find.byKey(const ValueKey('sheet-content'));

Widget _tall() => ListView(
  key: const ValueKey('sheet-content'),
  children: [for (var i = 0; i < 60; i++) SizedBox(height: 40, child: Text('Row $i'))],
);

void main() {
  testWidgets('a tall sheet opens full screen, swipes to 2/3, and closes', (tester) async {
    await _open(tester, _tall());
    expect(tester.getSize(_sheet).height, closeTo(_screen.height, 80));
    final fullTop = tester.getTopLeft(_sheet).dy;
    expect(fullTop, lessThan(80));

    // Drag the handle down a little: it settles at two thirds.
    final handle = tester.getCenter(_handle);
    await tester.flingFrom(handle, const Offset(0, 160), 300);
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsOneWidget);
    expect(tester.getSize(_sheet).height, closeTo(_screen.height * kSheetDetent, 80));

    // Drag it back up: full screen again.
    await tester.flingFrom(tester.getCenter(_handle), const Offset(0, -400), 1500);
    await tester.pumpAndSettle();
    expect(tester.getSize(_sheet).height, closeTo(_screen.height, 80));

    // Pull it all the way down: it closes.
    await tester.flingFrom(tester.getCenter(_handle), const Offset(0, 700), 3000);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
  });

  testWidgets('a full-screen sheet stays clear of the status bar', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 48);
    await _open(tester, _tall());
    expect(tester.getTopLeft(_handle).dy, 48, reason: 'the handle lies under the status bar');
    expect(tester.getTopLeft(find.byType(GlassSurface).last).dy, 0, reason: 'the surface still fills the corners');

    // On the way up the handle is never under it either.
    final drag = await tester.startGesture(tester.getCenter(_handle));
    for (var dy = 0; dy < 300; dy += 10) {
      await drag.moveBy(const Offset(0, 10));
      await tester.pump();
      expect(tester.getTopLeft(_handle).dy, greaterThanOrEqualTo(48));
    }
    await drag.up();
    await tester.pumpAndSettle();

    // At two thirds there is no status bar to stay clear of.
    expect(tester.getTopLeft(_handle).dy, moreOrLessEquals(_screen.height * (1 - kSheetDetent), epsilon: 1));
  });

  testWidgets('corners are round at 2/3 and sharp at full screen', (tester) async {
    await _open(tester, _tall());
    double radius() =>
        tester.widget<GlassSurface>(find.byType(GlassSurface).last).borderRadius!.resolve(TextDirection.ltr).topLeft.x;

    expect(radius(), 0);
    await tester.flingFrom(tester.getCenter(_handle), const Offset(0, 160), 300);
    await tester.pumpAndSettle();
    expect(radius(), greaterThan(8));
  });

  testWidgets('a short sheet hugs its content and closes with a swipe', (tester) async {
    await _open(tester, const SizedBox(key: ValueKey('sheet-content'), height: 120, child: Text('Short')));
    expect(tester.getSize(_sheet).height, 120);
    expect(find.text('Short'), findsOneWidget);
    await tester.flingFrom(tester.getCenter(_sheet), const Offset(0, 300), 2500);
    await tester.pumpAndSettle();
    expect(find.text('Short'), findsNothing);
  });
}
