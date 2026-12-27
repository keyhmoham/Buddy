import 'package:buddy/src/design/widgets/docked_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<double> openedWidth(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPageOrDock<void>(
                context,
                (_) => Scaffold(
                  appBar: AppBar(leading: const BackButton(), title: const Text('Agents')),
                  body: const SizedBox.expand(key: Key('page')),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final width = tester.getSize(find.byKey(const Key('page'))).width;
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Agents'), findsNothing, reason: 'Back closes it');
    return width;
  }

  testWidgets('a page is full screen on a phone and a side panel on a wide screen', (tester) async {
    expect(await openedWidth(tester, const Size(390, 844)), 390);
    expect(await openedWidth(tester, const Size(1600, 1000)), 560);
  });
}
