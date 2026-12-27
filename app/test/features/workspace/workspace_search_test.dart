import 'package:buddy/src/features/workspace/presentation/workspace_search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

/// A space with many documents and, far behind them, a few pictures.
class _Node extends FakeBuddyService {
  final offsets = <int>[];
  final files = [
    for (var i = 0; i < 100; i++) {'id': '$i', 'name': 'file $i', 'mime': i < 60 ? 'application/pdf' : 'image/png'},
  ];

  @override
  Future<List<Map<String, dynamic>>> fetchFiles(
    String spaceId, {
    String? roomId,
    int limit = 100,
    int offset = 0,
  }) async {
    offsets.add(offset);
    return files.skip(offset).take(limit).toList();
  }
}

void main() {
  test('pictures behind many other files are found, each once', () async {
    final node = _Node(), app = TestApp(node)..signIn();
    final search = workspaceSearchProvider((section: 'Media', global: false, feed: false, spaceId: 's', query: ''));
    app.container.listen(search, (_, _) {});
    await pumpEventQueue();
    expect(app.read(search).loading, isFalse);
    expect(app.read(search).items.first.title, 'file 60');
    expect(app.read(search).more, isTrue);

    await app.read(search.notifier).loadMore();
    await app.read(search.notifier).loadMore();
    expect([for (final hit in app.read(search).items) hit.title], [for (var i = 60; i < 100; i++) 'file $i']);
    expect(app.read(search).more, isFalse);
    expect(node.offsets, [0, 24, 48, 72, 96], reason: 'it goes on after what the node sent, not after what matched');
  });
}
