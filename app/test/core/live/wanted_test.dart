import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/live/wanted.dart';

void main() {
  late Wanted<String, int> wanted;
  late List<int?> shown;
  late List<int> sent, agreed;
  late Map<int, Completer<void>> answers;

  Future<void> ask(int value) => wanted.ask(
    'chat',
    value,
    send: (value) {
      sent.add(value);
      return (answers[value] = Completer()).future;
    },
    agreed: agreed.add,
  );

  setUp(() {
    shown = [];
    sent = [];
    agreed = [];
    answers = {};
    wanted = Wanted(() => shown.add(wanted['chat']));
  });

  test('it is wanted until the node agrees', () async {
    final asked = ask(1);
    expect(wanted['chat'], 1);
    expect(wanted.all, {'chat': 1});
    answers[1]!.complete();
    await asked;
    expect(wanted['chat'], isNull);
    expect(agreed, [1]);
    expect(shown, [1, null]);
  });

  test('a refusal is thrown and leaves nothing wanted', () async {
    final asked = expectLater(ask(1), throwsStateError);
    answers[1]!.completeError(StateError('no'));
    await asked;
    expect(wanted['chat'], isNull);
    expect(agreed, isEmpty);
  });

  test('of what is asked meanwhile only the last is sent, after the first', () async {
    final all = Future.wait([ask(1), ask(2), ask(3)]);
    expect(wanted['chat'], 3);
    expect(sent, [1]);
    answers[1]!.complete();
    await pumpEventQueue();
    expect(wanted['chat'], 3);
    expect(sent, [1, 3]);
    answers[3]!.complete();
    await all;
    expect(agreed, [1, 3]);
  });

  test('that the first was refused does not matter once something else is wanted', () async {
    final all = Future.wait([ask(1), ask(2)]);
    answers[1]!.completeError(StateError('no'));
    await pumpEventQueue();
    answers[2]!.complete();
    await all;
    expect(agreed, [2]);
  });

  test('what another person asked for is not agreed to', () async {
    final asked = ask(1);
    wanted.clear();
    answers[1]!.complete();
    await asked;
    expect(wanted['chat'], isNull);
    expect(agreed, isEmpty);
  });
}
