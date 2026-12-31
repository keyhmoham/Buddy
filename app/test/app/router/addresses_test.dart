import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/router/not_found_page.dart';
import 'package:tooti/src/app/router/over_pages.dart';
import 'package:tooti/src/features/account/domain/account_area.dart';
import 'package:tooti/src/features/settings/presentation/settings_pane.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

import '../../fake_tooti_service.dart';
import '../../support/address_match.dart';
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
    for (final page in [
      AppPaths.assistant,
      AppPaths.direct(maya),
      AppPaths.messengerChat('telegram', 'c1'),
      AppPaths.space(FakeTootiService.atlasId),
      AppPaths.space(FakeTootiService.atlasId, room: 'a1'),
    ])
      for (final part in ['desk', 'library/agents', 'library/media']) '$page/$part',
    '${AppPaths.space(FakeTootiService.atlasId)}/feed',
    '${AppPaths.space(FakeTootiService.atlasId, room: 'a1')}/chat',
    '${AppPaths.space(FakeTootiService.atlasId, room: 'a1')}/library/files',
    AppPaths.explore,
    for (final tab in ['personal', 'rooms', 'messengers', 'messengers/telegram']) AppPaths.chatList(tab),
    for (final tab in ['chats', 'people', 'channels', 'posts', 'apps']) AppPaths.search(query: 'atlas', tab: tab),
    AppPaths.search(tab: 'chats', only: 'photo'),
    AppPaths.besideExplore(AppPaths.direct(maya)),
    AppPaths.besideExplore(AppPaths.direct(maya), query: 'atlas', tab: 'people'),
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
    for (final tab in ['agents', 'apps']) AppPaths.store(tab),
    AppPaths.themes,
    AppPaths.themeStudio(),
    for (final tab in ['colour', 'style', 'all']) AppPaths.themeStudio(tab),
    AppPaths.myAgents(),
    AppPaths.myAgents('apps'),
    AppPaths.music,
    AppPaths.following(),
    AppPaths.following('decillion'),
    AppPaths.channels,
    AppPaths.tasks(),
    for (final tab in ['needs-you', 'working', 'suggested', 'done']) AppPaths.tasks(tab),
    AppPaths.requests,
    AppPaths.widgets(),
    AppPaths.widgets(FakeTootiService.atlasId),
    AppPaths.messengers,
    AppPaths.notifications(),
    AppPaths.notifications('invites'),
    AppPaths.devices,
    AppPaths.themePage('island'),
    AppPaths.find(),
    AppPaths.find(tab: 'posts'),
    AppPaths.find(space: FakeTootiService.atlasId),
    AppPaths.find(space: FakeTootiService.atlasId, tab: 'media'),
    AppPaths.find(space: FakeTootiService.atlasId, tab: 'everywhere/posts', query: 'plan'),
    for (final area in AccountArea.values) AppPaths.account(area.name),
    AppPaths.developer(),
    AppPaths.developer('platform-api'),
    AppPaths.admin(),
    AppPaths.admin('users'),
    AppPaths.adminUser(maya),
    AppPaths.adminUser(maya, tab: 'wallet'),
    AppPaths.adminProject(FakeTootiService.atlasId, tab: 'cost'),
    AppPaths.adminOrg('org-1'),
    AppPaths.newChat,
    AppPaths.connect('telegram'),
    AppPaths.connect('claudeai', onDevice: true),
    AppPaths.found('bluesky', 'people', 'did:plc:1'),
    AppPaths.found('bluesky', 'people', 'did:plc:1', tab: 'media', login: 'L2'),
    AppPaths.postTalk('instagram', 'post:1'),
    AppPaths.reels(),
    AppPaths.reels(network: 'instagram', id: 'post:1'),
    AppPaths.stories('instagram', 'story:u1'),
    AppPaths.chatProfile('telegram', 'c1'),
    AppPaths.chatPerson('telegram', 'c1', 'u1'),
    AppPaths.chatSearch('telegram', 'c1'),
    AppPaths.chatMedia('telegram', 'c1'),
    AppPaths.chatMedia('telegram', 'c1', links: true),
    AppPaths.agentTalk('agent-1'),
    AppPaths.musicQueue,
    AppPaths.follows(maya, following: false),
    AppPaths.follows(maya, following: true),
    AppPaths.setup,
    AppPaths.sharedFolders,
    AppPaths.roomWork('a1', space: FakeTootiService.atlasId),
    AppPaths.roomRoutines('a1', space: FakeTootiService.atlasId),
    AppPaths.roomRoutines('a1', space: FakeTootiService.atlasId, tab: 'paused'),
    AppPaths.computer(FakeTootiService.atlasId),
    AppPaths.computer(FakeTootiService.atlasId, full: true),
    AppPaths.file(FakeTootiService.atlasId, '/docs/plan.md'),
    AppPaths.preview('/v1/proxy/px1/docs/index.html', space: FakeTootiService.atlasId),
    AppPaths.preview('/v1/proxy/px1/'),
    AppPaths.runningApp('tool-1', space: FakeTootiService.atlasId),
    AppPaths.runningApp('tool-1'),
    AppPaths.addApp(FakeTootiService.atlasId),
    AppPaths.addApp(FakeTootiService.atlasId, filter: 'oauth2'),
    AppPaths.spaceFeed(FakeTootiService.atlasId),
    AppPaths.gadget('g1', space: FakeTootiService.atlasId),
  ];

  test('the list above names every page that opens over a place', () {
    bool fits(String pattern, String address) => matchAddress(pattern, Uri.parse(address).pathSegments) != null;

    expect([
      for (final (path, _) in everyOverPage())
        // The player goes by itself when nothing plays: see panels_test.dart.
        if (![...over, AppPaths.musicPlayer].any((address) => fits(path, address))) path,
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
          expect(find.textContaining(RegExp(r'Closure|Instance of|\bnull\b')), findsNothing);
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
