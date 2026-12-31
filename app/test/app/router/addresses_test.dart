import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/router/not_found_page.dart';
import 'package:tooti/src/app/router/over_pages.dart';
import 'package:tooti/src/features/account/domain/account_area.dart';
import 'package:tooti/src/features/settings/presentation/settings_pane.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

import '../../fake_tooti_service.dart';
import '../../support/fake_browser.dart';

/// Every page opens at its address by itself, as a link or a reload opens it,
/// and keeps the address.
void main() {
  const maya = '00000000000000010000000000000042';
  final places = [
    AppPaths.chats,
    AppPaths.assistant,
    AppPaths.direct(maya),
    AppPaths.space(FakeTootiService.atlasId),
    AppPaths.space(FakeTootiService.atlasId, room: 'a1'),
    AppPaths.explore,
    AppPaths.search(query: 'atlas', tab: 'people'),
    AppPaths.besideExplore(AppPaths.direct(maya)),
    AppPaths.settings,
    for (final pane in SettingsPane.values) AppPaths.setting(pane.name),
  ];
  final over = [
    AppPaths.person(maya),
    AppPaths.person('', handle: 'maya'),
    AppPaths.agent('agent-1', space: FakeTootiService.atlasId),
    AppPaths.app('tool-1'),
    AppPaths.spaceProfile(FakeTootiService.atlasId),
    AppPaths.room('a1', space: FakeTootiService.atlasId),
    AppPaths.post('p1'),
    AppPaths.store(),
    AppPaths.store(tab: 'agents'),
    AppPaths.themes,
    AppPaths.themeStudio,
    AppPaths.myAgents,
    AppPaths.music,
    AppPaths.following,
    AppPaths.channels,
    AppPaths.tasks,
    AppPaths.requests,
    AppPaths.widgets,
    AppPaths.messengers,
    AppPaths.notifications,
    AppPaths.devices,
    AppPaths.themePage('island'),
    AppPaths.find(),
    AppPaths.find(space: FakeTootiService.atlasId),
    for (final area in AccountArea.values) AppPaths.account(area.name),
    AppPaths.developer(),
    AppPaths.developer('platform-api'),
    AppPaths.admin(),
    AppPaths.admin('users'),
    AppPaths.adminUser(maya),
    AppPaths.adminUser(maya, tab: 'wallet'),
    AppPaths.adminProject(FakeTootiService.atlasId, tab: 'cost'),
  ];

  test('the list above names every page that opens over a place', () {
    bool fits(String pattern, String address) {
      final names = pattern.split('/'), path = Uri.parse(address).pathSegments;
      return names.length == path.length && names.indexed.every((n) => n.$2.startsWith(':') || n.$2 == path[n.$1]);
    }

    expect([
      for (final (path, _) in everyOverPage())
        if (!over.any((address) => fits(path, address))) path,
    ], isEmpty);
  });

  for (final (name, size) in [('phone', FakeBrowser.phone), ('desktop', FakeBrowser.desktop)]) {
    group(name, () {
      for (final address in [...places, ...over]) {
        testWidgets(address, (tester) async {
          final browser = FakeBrowser(tester, address: address, size: size);
          await browser.open(service: FakeTootiService());
          expect(tester.takeException(), isNull);
          expect(browser.visited, [address]);
          expect(find.byType(NotFoundPage), findsNothing);
        });
      }

      testWidgets('a page nobody made is said so, and leads home', (tester) async {
        for (final address in ['/nothing/here', '/settings/nothing', '/admin/health/nothing']) {
          final browser = FakeBrowser(tester, address: address, size: size);
          await browser.open();
          expect(find.byType(NotFoundPage), findsOneWidget, reason: address);
          await tester.tap(find.text('Go home'));
          await tester.pumpAndSettle();
          expect(find.byType(NotFoundPage), findsNothing);
          expect(browser.address, size == FakeBrowser.phone ? AppPaths.chats : AppPaths.explore);
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('the administration is no page for the others', (tester) async {
        final browser = FakeBrowser(tester, address: AppPaths.admin('users'), size: size);
        await browser.open(service: FakeTootiService(admin: false));
        expect(find.byType(NotFoundPage), findsOneWidget);
      });
    });
  }

  test('an address keeps whatever an id is made of', () {
    for (final id in ['-100123', r'!room:server.org', 'a/b', 'شناسه', '120363@g.us', 'a?b#c', '50%']) {
      final address = Uri.parse(AppPaths.messengerChat('telegram', id));
      expect(address.pathSegments, ['chats', 'telegram', id]);
      expect(address.hasQuery || address.hasFragment, isFalse);
    }
  });
}
