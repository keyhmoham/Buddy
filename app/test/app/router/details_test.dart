import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/widgets/app_menu.dart';
import 'package:tooti/src/design/widgets/page_parts.dart';
import 'package:tooti/src/domain/models/room_message.dart';
import 'package:tooti/src/features/admin/presentation/admin_project_page.dart';
import 'package:tooti/src/features/admin/presentation/admin_user_page.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:tooti/src/shared/console/console_table.dart';

import '../../fake_tooti_service.dart';
import '../../features/admin/admin_fixtures.dart';
import '../../support/fake_browser.dart';

/// A room with threads beside its main one.
class _Threads extends FakeTootiService {
  /// The node does not tell the threads.
  bool failing = false;
  final gone = <String>{};

  @override
  Future<({RoomThread main, List<RoomThread> threads})> fetchRoomThreads(String spaceId, String roomId) async {
    if (failing) throw Exception('no answer');
    return (
      main: RoomThread(id: roomId, title: 'Main', isMain: true),
      threads: [
        for (final (id, title) in const [('t1', 'Launch plan'), ('t2', 'Budget')])
          if (!gone.contains(id)) RoomThread(id: id, title: title),
      ],
    );
  }
}

/// The parts of a page that is about one thing have addresses too: the threads
/// of a room, and one person or one project in the administration.
void main() {
  const room = '/chats/spaces/${FakeTootiService.atlasId}/a1';

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  /// The thread the open room shows; "" for its main one.
  String shown(WidgetTester tester) {
    final chat = tester.widget<RoomChat>(find.byType(RoomChat));
    return chat.roomId == chat.threadRoomId ? '' : chat.roomId;
  }

  Future<void> pick(WidgetTester tester, String thread) async {
    tester.widget<RoomChat>(find.byType(RoomChat)).chrome!.openThreads!();
    await tester.pumpAndSettle();
    await tap(tester, find.text(thread).last);
  }

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    group(name, () {
      testWidgets('a link to a thread opens it, in its room', (tester) async {
        final browser = FakeBrowser(tester, address: '$room/t2', size: size);
        await browser.open(service: _Threads());
        expect(shown(tester), 't2');
        expect(tester.widget<RoomChat>(find.byType(RoomChat)).threadTitle, 'Budget');
        expect(browser.visited, ['$room/t2']);
      });

      testWidgets('back and forward go through the threads', (tester) async {
        final browser = FakeBrowser(tester, address: '/chats', size: size);
        await browser.open(service: _Threads());
        await browser.type(room);
        await pick(tester, 'Launch plan');
        expect(shown(tester), 't1');
        await pick(tester, 'Budget');
        await pick(tester, 'Main');
        expect(browser.visited, ['/chats', room, '$room/t1', '$room/t2', room]);
        await browser.back();
        expect(shown(tester), 't2');
        await browser.back();
        expect(shown(tester), 't1');
        await browser.back();
        expect(shown(tester), '');
        await browser.forward();
        expect(shown(tester), 't1');
        expect(browser.address, '$room/t1');
      });

      testWidgets('a thread that is gone leaves its room, and no step back to it', (tester) async {
        final browser = FakeBrowser(tester, address: '/chats', size: size);
        await browser.open(service: _Threads());
        await browser.type('$room/gone');
        expect(shown(tester), '');
        expect(browser.visited, ['/chats', room]);

        await pick(tester, 'Budget');
        await browser.type('$room/gone');
        expect(shown(tester), '');
        expect(browser.visited, ['/chats', room, '$room/t2', room]);
        await browser.back();
        expect(shown(tester), 't2');
      });

      testWidgets('back does not open a thread that was deleted meanwhile', (tester) async {
        final browser = FakeBrowser(tester, address: '/chats', size: size);
        final service = _Threads();
        await browser.open(service: service);
        await browser.type('$room/t1');
        await pick(tester, 'Budget');
        service.gone.add('t1');
        await browser.back();
        expect(shown(tester), '');
        expect(browser.address, room);
      });

      testWidgets('a thread keeps its address while the threads cannot be read', (tester) async {
        final browser = FakeBrowser(tester, address: '$room/t1', size: size);
        await browser.open(service: _Threads()..failing = true);
        expect(shown(tester), 't1');
        expect(browser.visited, ['$room/t1']);
      });

      testWidgets('a person opens from the list, at an address with the open part', (tester) async {
        final browser = FakeBrowser(tester, address: '/admin/users', size: size);
        await browser.open(service: _admin());
        await tap(
          tester,
          find.descendant(of: find.byType(ConsoleTable), matching: find.textContaining('Ada Lovelace')).first,
        );
        final person = browser.address;
        expect(person, matches(r'^/admin/users/acct-\w+$'));
        expect(find.byType(UserPage), findsOneWidget);
        await tap(tester, find.descendant(of: find.byType(UserPage), matching: find.text('Wallet')).first);
        expect(browser.visited, ['/admin/users', '$person/wallet']);
        expect(find.byType(UserPage), findsOneWidget);
        await browser.back();
        expect(find.byType(UserPage), findsNothing);
        expect(find.byType(ConsoleTable), findsOneWidget);
      });

      testWidgets('a link to a project stands over the list of them', (tester) async {
        const project = '/admin/projects/space-000000000000000001';
        final browser = FakeBrowser(tester, address: '$project/people', size: size);
        await browser.open(service: _admin());
        expect(tester.widget<ProjectPage>(find.byType(ProjectPage)).tab, 'people');
        expect(browser.visited, ['$project/people']);
        await tap(tester, find.byTooltip('Close').last);
        expect(find.byType(ProjectPage), findsNothing);
        expect(find.byType(ConsoleTable), findsOneWidget);
        expect(browser.address, '/admin/projects');
      });

      testWidgets('a person who was deleted has no page, and is off the list', (tester) async {
        final browser = FakeBrowser(tester, address: '/admin/users', size: size);
        final service = _admin();
        await browser.open(service: service);
        final ada = find.descendant(of: find.byType(ConsoleTable), matching: find.textContaining('Ada Lovelace'));
        await tap(tester, ada.first);
        service.fixtures['users.accounts_list'] = {'accounts': <Map<String, dynamic>>[]};
        await tap(
          tester,
          find.descendant(of: find.byType(UserPage), matching: find.byType(AppPopupMenuButton<String>)).first,
        );
        await tap(tester, find.text('Delete user').last);
        await tap(tester, find.text('I understand this cannot be undone'));
        await tap(tester, find.widgetWithText(WideButton, 'Delete user').last);
        expect(find.byType(UserPage), findsNothing);
        expect(browser.address, '/admin/users');
        expect(ada, findsNothing);
      });

      testWidgets('someone who is not on the node any more is said to be gone', (tester) async {
        final browser = FakeBrowser(tester, address: '/admin/users/nobody', size: size);
        await browser.open(service: _admin());
        expect(find.text('Not on this node any more'), findsOneWidget);
      });
    });
  }
}

AdminFakeService _admin() => AdminFakeService({
  ...adminFixtures(),
  'auth.me': {'id': 'me', 'handle': 'test', 'is_admin': true},
});
