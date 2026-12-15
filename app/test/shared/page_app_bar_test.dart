import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy/src/shared/widgets/page_app_bar.dart';

void main() {
  testWidgets('title stays fixed while the body scrolls', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: PageAppBar(title: const Text('Decillion Store')),
            body: ListView(children: [
              for (var i = 0; i < 60; i++) SizedBox(height: 80, child: Text('row $i')),
            ]),
          ),
        ),
      ),
    ));
    final before = tester.getTopLeft(find.text('Decillion Store'));
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Decillion Store')), before);
    expect(tester.widget<PageAppBar>(find.byType(PageAppBar)).toolbarHeight, PageAppBar.height);
  });
}
