import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buddy/src/features/conversation/presentation/widgets/link_preview_card.dart';

void main() {
  test('the first address worth a card is found', () {
    expect(firstLink('see https://example.com/a?b=1, ok'), 'https://example.com/a?b=1');
    expect(firstLink('no link'), isNull);
    expect(firstLink('`https://code.example.com` ```\nhttps://block.example.com\n```'), isNull);
    expect(firstLink('pic https://example.com/x.png then https://example.org/page'), 'https://example.org/page');
    expect(firstLink('(https://example.com/wiki/A_(b)).'), 'https://example.com/wiki/A_(b)');
    expect(firstLink('(see https://example.com/x)'), 'https://example.com/x');
    expect(firstLink('http://localhost/x'), isNull);
  });

  testWidgets('a message with a link gets its card by itself, with no tap', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LinkPreviewCard(
          service: null,
          text: 'look at https://example.com/post now',
          color: Colors.black,
          load: (u) async {
            asked.add(u);
            return const LinkPreviewData(url: 'https://example.com/post', title: 'A post', description: 'About it', site: 'example.com');
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(asked, ['https://example.com/post']);
    expect(find.text('A post'), findsOneWidget);
    expect(find.text('About it'), findsOneWidget);
  });

  testWidgets('nothing is asked when previews are off or there is no link', (tester) async {
    var calls = 0;
    Future<LinkPreviewData?> load(String u) async {
      calls++;
      return null;
    }

    await tester.pumpWidget(MaterialApp(
      home: Column(children: [
        LinkPreviewCard(service: null, text: 'https://example.com/a', color: Colors.black, enabled: false, load: load),
        LinkPreviewCard(service: null, text: 'just words', color: Colors.black, load: load),
      ]),
    ));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
}
