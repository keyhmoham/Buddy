import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/theme/telegram_chat_style.dart';

void main() {
  const rect = Rect.fromLTWH(20, 10, 200, 60);

  test('a sender-side tail reaches past the bubble, on the sender side only', () {
    final right = const TelegramBubbleBorder(tailAtRight: true).getOuterPath(rect).getBounds();
    expect(right.right, closeTo(rect.right + 6, .01));
    expect(right.left, closeTo(rect.left, .01));
    final left = const TelegramBubbleBorder(tailAtRight: false).getOuterPath(rect).getBounds();
    expect(left.left, closeTo(rect.left - 6, .01));
    expect(left.right, closeTo(rect.right, .01));
  });

  test('a message joined below has no tail, and the joined corner is tight', () {
    final joined = const TelegramBubbleBorder(
      tailAtRight: true,
      joinedAbove: true,
      joinedBelow: true,
    ).getOuterPath(rect);
    expect(joined.getBounds(), rect);
    // 6dp near corner: the point 4dp in from the top right corner along each edge is inside the body, 17dp-round would clip it.
    expect(joined.contains(const Offset(218, 12)), isTrue);
    final round = const TelegramBubbleBorder(tailAtRight: true, joinedBelow: true).getOuterPath(rect);
    expect(round.contains(const Offset(218, 12)), isFalse);
  });

  testWidgets('a message takes its share of the window, within bounds', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    expect(TelegramChat.maxBubble(context, 390), closeTo(290, 1));
    expect(TelegramChat.maxBubble(context, 2000), 480);
    expect(TelegramChat.maxBubble(context, 200), 240);
  });

  test('sender colours are stable per sender', () {
    expect(TelegramChat.senderColor('abc'), TelegramChat.senderColor('abc'));
  });
}
