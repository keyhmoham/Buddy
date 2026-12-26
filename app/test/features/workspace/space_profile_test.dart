import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/domain/models/profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/space_profile.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';

/// Remembers what was asked of it.
class _Service extends FakeBuddyService {
  final calls = <String>[];

  /// Whether the reader is in the space.
  bool member = true;

  @override
  Future<SpaceProfile> fetchSpaceProfile(String spaceId) async {
    final s = await super.fetchSpaceProfile(spaceId);
    return SpaceProfile(
      id: s.id,
      name: s.name,
      description: s.description,
      public: s.public,
      ownerHandle: s.ownerHandle,
      memberCount: s.memberCount,
      rooms: s.rooms,
      amMember: member,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSpaceMembers(
    String spaceId, {
    String kind = '',
    int limit = 50,
    int offset = 0,
  }) => member
      ? super.fetchSpaceMembers(spaceId, kind: kind, limit: limit)
      : Future.error('not a member');

  @override
  Future<void> updateSpace(
    String spaceId, {
    String? name,
    String? description,
    bool? public,
  }) async => calls.add('edit:$name:$description:$public');

  @override
  Future<void> setMemberRole(
    String spaceId,
    String memberId,
    String role,
  ) async => calls.add('role:$memberId:$role');

  @override
  Future<void> joinSpace(String spaceId) async {
    calls.add('join');
    member = true;
  }

  @override
  Future<void> leaveSpace(String spaceId) async => calls.add('leave');

  @override
  Future<void> deleteSpace(String spaceId) async => calls.add('delete');
}

void main() {
  late _Service service;
  setUp(() => service = _Service());

  Future<List<String?>> open(
    WidgetTester tester,
    String spaceId, {
    Size size = const Size(430, 2400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final deps = AppDependencies.withService(service);
    deps.sessionController.setSession(
      const Session(
        accountId: 'me',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeBuddyService.homeId,
      ),
    );
    final closed = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => closed.add(
              await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) =>
                      SpaceProfilePage(dependencies: deps, spaceId: spaceId),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return closed;
  }

  double topOf(WidgetTester tester, Finder f) => tester.getTopLeft(f.first).dy;

  testWidgets('its parts stand in the order every profile has them', (
    tester,
  ) async {
    await open(tester, FakeBuddyService.atlasId);
    expect(find.byKey(const ValueKey('group-title')), findsOneWidget);
    expect(find.text('3 members · public space'), findsOneWidget);
    final parts = [
      find.byKey(const ValueKey('profile-edit')),
      find.text('Files'),
      find.text('About'),
      find.byKey(const ValueKey('new-room')),
      find.text('Members'),
      find.byKey(const ValueKey('member-u1')),
      find.text('LLM usage'),
      find.byKey(const ValueKey('leave-group')),
    ];
    final tops = [for (final p in parts) topOf(tester, p)];
    expect(tops, [...tops]..sort());
    // What the rooms and the agents used, and the way to limit it.
    expect(find.text('Per room chat'), findsOneWidget);
    expect(find.text('Per agent'), findsOneWidget);
    expect(find.text('Set budget'), findsOneWidget);
    expect(find.text('@test (you)'), findsOneWidget);
  });

  testWidgets('an owner deletes it, after agreeing, and the page closes', (
    tester,
  ) async {
    final closed = await open(tester, FakeBuddyService.atlasId);
    expect(find.text('Leave workspace'), findsNothing);
    await tester.tap(find.text('Delete workspace'));
    await tester.pumpAndSettle();
    expect(find.textContaining('permanently deletes'), findsOneWidget);
    expect(service.calls, isEmpty);
    // A step that cannot be taken back waits for the tick.
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete workspace'));
    await tester.pumpAndSettle();
    expect(service.calls, ['delete']);
    expect(closed, [leftSpace]);
  });

  testWidgets('a member leaves it, and is offered nothing they may not do', (
    tester,
  ) async {
    final closed = await open(tester, FakeBuddyService.sharedId);
    expect(find.text('Delete workspace'), findsNothing);
    expect(find.byKey(const ValueKey('profile-edit')), findsNothing);
    expect(find.byKey(const ValueKey('new-room')), findsNothing);
    expect(find.byKey(const ValueKey('member-menu-u1')), findsNothing);
    expect(find.text('Set budget'), findsNothing);
    await tester.tap(find.text('Leave workspace'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Leave Shared Desk?'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Leave workspace'));
    await tester.pumpAndSettle();
    expect(service.calls, ['leave']);
    expect(closed, [leftSpace]);
  });

  testWidgets('someone who is not in it sees it and can join', (tester) async {
    service.member = false;
    await open(tester, FakeBuddyService.sharedId);
    expect(find.text('general'), findsOneWidget);
    expect(find.text('Members'), findsNothing);
    expect(find.byKey(const ValueKey('leave-group')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('profile-action')));
    await tester.pumpAndSettle();
    expect(service.calls, ['join']);
    expect(find.byKey(const ValueKey('profile-action')), findsNothing);
    expect(find.text('Members'), findsOneWidget);
  });

  testWidgets('an edit sends only what changed', (tester) async {
    await open(tester, FakeBuddyService.atlasId);
    await tester.tap(find.byKey(const ValueKey('profile-edit')));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Renamed');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(service.calls, ['edit:Renamed:null:null']);
  });

  testWidgets('an owner makes a member an admin', (tester) async {
    await open(tester, FakeBuddyService.atlasId);
    expect(find.byKey(const ValueKey('member-menu-me')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('member-menu-u1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('member-role-member')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('member-role-admin')));
    await tester.pumpAndSettle();
    expect(service.calls, ['role:u1:admin']);
  });

  testWidgets('it fits a small phone', (tester) async {
    await open(tester, FakeBuddyService.homeId, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.byIcon(AppIcons.trash2), 300);
    expect(tester.takeException(), isNull);
  });
}
