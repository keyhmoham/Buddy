import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/link_preview_card.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeTootiService {
  final asked = <String>[];

  @override
  Future<Map<String, dynamic>> actionMap(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    asked.add('${body['url']}');
    return {
      'preview': {'url': body['url'], 'title': 'A post', 'description': 'About it', 'site': 'example.com'},
    };
  }
}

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
    final node = _Node();
    await tester.pumpWidget(
      TestApp(node).wrap(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LinkPreviewCard(text: 'look at https://example.com/post now', color: Colors.black),
                LinkPreviewCard(text: 'again: https://example.com/post', color: Colors.black),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.asked, ['https://example.com/post'], reason: 'one page is read once');
    expect(find.text('A post'), findsNWidgets(2));
    expect(find.text('About it'), findsNWidgets(2));
  });

  testWidgets('nothing is asked when previews are off or there is no link', (tester) async {
    final node = _Node();
    await tester.pumpWidget(
      TestApp(node).wrap(
        const MaterialApp(
          home: Column(
            children: [
              LinkPreviewCard(text: 'https://example.com/a', color: Colors.black, enabled: false),
              LinkPreviewCard(text: 'just words', color: Colors.black),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.asked, isEmpty);
  });
}
