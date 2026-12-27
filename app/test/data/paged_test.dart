import 'dart:async';

import 'package:buddy/src/data/paged.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers [pages] one after another; a null page is a failure.
class _Numbers extends PagedNotifier<int> {
  static List<List<int>?> pages = [];
  static int reads = 0;
  static Completer<void>? gate;

  @override
  Future<({List<int> items, bool more})> read(List<int> before) async {
    reads++;
    final page = pages.removeAt(0);
    await gate?.future;
    if (page == null) throw StateError('no answer');
    return (items: page, more: pages.isNotEmpty);
  }
}

final _numbers = AsyncNotifierProvider<_Numbers, Paged<int>>(_Numbers.new);

void main() {
  late ProviderContainer c;
  setUp(() {
    _Numbers.reads = 0;
    _Numbers.gate = null;
    c = ProviderContainer(retry: (_, _) => null);
    addTearDown(c.dispose);
  });
  Paged<int> now() => c.read(_numbers).requireValue;

  test('the next page is put after the first, what repeats is there once', () async {
    _Numbers.pages = [
      [1, 2],
      [2, 3],
    ];
    await c.read(_numbers.future);
    expect(now().items, [1, 2]);
    expect(now().hasMore, isTrue);
    await c.read(_numbers.notifier).more();
    expect(now().items, [1, 2, 3]);
    expect(now().hasMore, isFalse);
    await c.read(_numbers.notifier).more();
    expect(_Numbers.reads, 2, reason: 'the list has ended');
  });

  test('a node that ignores where to start ends the list', () async {
    _Numbers.pages = [
      [1, 2],
      [1, 2],
      [1, 2],
    ];
    await c.read(_numbers.future);
    await c.read(_numbers.notifier).more();
    expect(now().items, [1, 2]);
    expect(now().hasMore, isFalse);
  });

  test('a list read again keeps as much as was there', () async {
    _Numbers.pages = [
      [1, 2],
      [3, 4],
      [5],
    ];
    await c.read(_numbers.future);
    await c.read(_numbers.notifier).more();
    expect(now().items, [1, 2, 3, 4]);
    _Numbers.pages = [
      [0, 1],
      [2, 3],
      [4, 5],
    ];
    c.invalidate(_numbers);
    await c.read(_numbers.future);
    expect(now().items, [0, 1, 2, 3], reason: 'whoever scrolled down stays there');
    expect(now().hasMore, isTrue);
  });

  test('two asks at once read one page', () async {
    _Numbers.pages = [
      [1],
      [2],
      [3],
    ];
    await c.read(_numbers.future);
    final gate = _Numbers.gate = Completer<void>();
    final both = [c.read(_numbers.notifier).more(), c.read(_numbers.notifier).more()];
    expect(now().loadingMore, isTrue);
    gate.complete();
    await Future.wait(both);
    expect(now().items, [1, 2]);
    expect(_Numbers.reads, 2);
  });

  test('a page that fails keeps what is there and can be asked for again', () async {
    _Numbers.pages = [
      [1],
      null,
      [2],
    ];
    await c.read(_numbers.future);
    await c.read(_numbers.notifier).more();
    expect(now().items, [1]);
    expect(now().moreError, isStateError);
    expect(now().hasMore, isTrue);
    await c.read(_numbers.notifier).more();
    expect(now().items, [1, 2]);
    expect(now().moreError, isNull);
  });
}
