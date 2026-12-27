import 'package:buddy/src/design/layout/feature_visibility.dart';
import 'package:buddy/src/design/layout/pane_layout.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/room_chat_chrome.dart';
import 'package:buddy/src/shared/library_presence.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_buddy_service.dart';
import '../support/test_app.dart';
import 'desk/compact_desk_test.dart' show fakeDesk, window;

class _Files extends FakeBuddyService {
  _Files(this.pages);
  final List<List<Map<String, dynamic>>> pages;
  int reads = 0;

  @override
  Future<List<Map<String, dynamic>>> fetchFiles(
    String spaceId, {
    String? roomId,
    int limit = 100,
    int offset = 0,
  }) async {
    reads++;
    final i = offset ~/ 100;
    return i < pages.length ? pages[i] : const [];
  }
}

class _Notes extends FakeBuddyService {
  _Notes(this.files);
  final Map<String, String> files;
  final reads = <String>[];

  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    if (action == 'sandbox_files') {
      reads.add('${body['path']}');
      return {'content': files['${body['path']}'] ?? ''};
    }
    return super.invokeAction(namespace, action, body: body, timeout: timeout, anonymous: anonymous);
  }
}

/// What the drawer of room 'r' in [space] shows with [service] as the node.
Future<Set<int>> libraryOf(FakeBuddyService service, String space, {bool whole = false, String agents = ''}) =>
    TestApp(service).read(roomLibraryProvider((space: space, room: 'r', whole: whole, agents: agents)).future);

void main() {
  setUp(PaneLayout.instance.reset);
  tearDown(PaneLayout.instance.reset);

  test('a feature put away stays away until what it holds changes', () {
    expect(FeatureVisibility.hidden(FeatureVisibility.desk, 's/r', 4), isFalse);
    FeatureVisibility.hide(FeatureVisibility.desk, 's/r', 4);
    expect(FeatureVisibility.hidden(FeatureVisibility.desk, 's/r', 4), isTrue);
    expect(FeatureVisibility.hidden(FeatureVisibility.desk, 's/r', 5), isFalse, reason: 'something new was put on it');
    expect(FeatureVisibility.hidden(FeatureVisibility.desk, 's/other', 4), isFalse, reason: 'another chat');
    expect(FeatureVisibility.hidden(FeatureVisibility.routines, 's/r', 4), isFalse, reason: 'another feature');
  });

  test('the Work and Routines entries show only while the room has some, and can be put away', () {
    final chrome = RoomChatChrome()..roomKey = 's/r';
    expect(chrome.showWork, isFalse);
    expect(chrome.showRoutines, isFalse);
    var told = 0;
    chrome.addListener(() => told++);
    chrome.setPresence(work: true, workStamp: 3, routines: 1);
    expect(told, 1);
    expect(chrome.showWork, isTrue);
    expect(chrome.showRoutines, isTrue);
    chrome.setPresence(work: true, workStamp: 3, routines: 1);
    expect(told, 1, reason: 'no change, no notice');

    chrome.hideRoutines();
    expect(chrome.showRoutines, isFalse);
    expect(chrome.showWork, isTrue);
    chrome.setPresence(routines: 2);
    expect(chrome.showRoutines, isTrue, reason: 'a routine was added: it comes back');
    chrome.setPresence(routines: 0);
    expect(chrome.showRoutines, isFalse);

    chrome.hideWork();
    expect(chrome.showWork, isFalse);
    chrome.setPresence(workStamp: 4);
    expect(chrome.showWork, isTrue, reason: 'the agents did something new');
  });

  test('a desk has content when an app is on it or something is drawn, and not before', () async {
    final (empty, _) = fakeDesk(const []);
    await Future<void>.delayed(Duration.zero);
    expect(empty.hasContent, isFalse);
    empty.dispose();

    final (apps, _) = fakeDesk([window('a', 't1', 0)]);
    await Future<void>.delayed(Duration.zero);
    expect((apps.hasDesk, apps.hasBoard, apps.hasContent), (true, false, true));
    apps.dispose();

    final (drawn, _) = fakeDesk(
      const [],
      items: const [
        {'id': 'n', 'kind': 'note', 'x': 0, 'y': 0, 'w': 10, 'h': 10, 'text': 'x'},
      ],
    );
    await Future<void>.delayed(Duration.zero);
    expect((drawn.hasDesk, drawn.hasBoard, drawn.hasContent), (false, true, true));
    drawn.dispose();
  });

  test('a room library offers a media tab only once a file of its kind exists', () async {
    final none = _Files([
      [
        {'name': 'a.pdf', 'mime': 'application/pdf'},
      ],
    ]);
    expect(await libraryOf(none, 's'), isEmpty);

    final some = _Files([
      [
        {'name': 'a.png', 'mime': 'image/png'},
        {'name': 'b.gif', 'mime': 'image/gif'},
        {'name': 'c.mp3', 'mime': 'audio/mpeg'},
      ],
    ]);
    expect(await libraryOf(some, 's'), {5, 6, 7});
  });

  test('older pages are read when the first page has no media', () async {
    final first = List.generate(100, (i) => {'name': 'f$i.pdf', 'mime': 'application/pdf'});
    final svc = _Files([
      first,
      [
        {'name': 'late.html', 'mime': 'text/html'},
      ],
    ]);
    expect(await libraryOf(svc, 's'), {4});
    expect(svc.reads, 2);
  });

  test('the Memory tab shows once the shared notes or an agent\'s own have something written', () async {
    final empty = _Notes({});
    expect(await libraryOf(empty, 'mem-empty', whole: true, agents: 'Ada'), isNot(contains(10)));
    expect(empty.reads, hasLength(2), reason: 'AGENTS.md and the agent\'s file');

    final written = _Notes({'AGENTS.md': 'Use tabs.'});
    final app = TestApp(written);
    final library = roomLibraryProvider((space: 'mem-full', room: 'r', whole: true, agents: ''));
    expect(await app.read(library.future), contains(10));
    app.container.invalidate(library);
    expect(await app.read(library.future), contains(10));
    expect(written.reads, hasLength(1), reason: 'a space known to have notes is not read again');
  });
}
