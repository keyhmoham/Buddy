import 'package:buddy/src/core/platform/native_text_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('browser menu is allowed only while a text field has focus', (tester) async {
    final calls = <bool>[];
    installNativeTextMenu(apply: calls.add);
    final node = FocusNode();
    final other = FocusNode();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: node),
              Focus(focusNode: other, child: const Text('x')),
            ],
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(calls.last, isTrue);
    other.requestFocus();
    await tester.pump();
    expect(calls.last, isFalse);
  });
}
