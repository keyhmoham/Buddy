import 'package:buddy/src/features/workspace/data/space_files.dart';
import 'package:buddy/src/features/workspace/data/space_notes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeBuddyService {
  /// What a read of the notes answers.
  Map<String, dynamic> notes = const {};
  final written = <String>[];

  /// 120 texts, with one picture among the oldest.
  final files = [
    for (var i = 0; i < 120; i++) {'id': 'f$i', 'mime': i == 110 ? 'image/png' : 'text/plain'},
  ];
  final offsets = <int>[];

  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    if (action != 'sandbox_files') {
      return super.invokeAction(namespace, action, body: body, timeout: timeout, anonymous: anonymous);
    }
    if (body['operation'] == 'read') return notes;
    written.add('${body['content']}');
    return const {'ok': true};
  }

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
  const notesOf = (space: 's1', agent: '');

  test('notes that could not be read are not shown as empty', () async {
    final app = TestApp(_Node()..notes = const {'ok': false, 'error': 'computer asleep'});
    app.container.listen(spaceNotesProvider(notesOf), (_, _) {});
    await expectLater(app.read(spaceNotesProvider(notesOf).future), throwsException);
    expect(app.read(spaceNotesProvider(notesOf)).hasValue, isFalse, reason: 'an empty page would be saved over them');
  });

  test('notes that are not there yet start empty and are kept', () async {
    final node = _Node()..notes = const {'ok': false, 'missing': true};
    final app = TestApp(node);
    app.container.listen(spaceNotesProvider(notesOf), (_, _) {});
    expect(await app.read(spaceNotesProvider(notesOf).future), '');
    await app.read(spaceNotesProvider(notesOf).notifier).save('Be kind');
    expect(node.written, ['Be kind']);
    expect(app.read(spaceNotesProvider(notesOf)).value, 'Be kind');
  });

  test('a tab of the library reads on until it has something to show', () async {
    final node = _Node();
    final app = TestApp(node);
    const pictures = (space: 's1', room: 'r1', tab: 6);
    app.container.listen(spaceFilesProvider(pictures), (_, _) {});
    final shown = await app.read(spaceFilesProvider(pictures).future);
    expect([for (final f in shown.items) f['id']], ['f110']);
    expect(shown.hasMore, isFalse);
    expect(node.offsets, [0, 50, 100]);
  });
}
