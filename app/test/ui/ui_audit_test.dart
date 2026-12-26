import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/src/app/app.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/features/account/presentation/account_panel.dart';
import 'package:buddy/src/features/agents/presentation/agents_screen.dart';
import 'package:buddy/src/features/workspace/presentation/profile/account_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/bot_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/room_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/space_profile.dart';

import 'package:buddy/src/features/routines/presentation/routines_panel.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_facility_tabs.dart';
import 'package:buddy/src/features/themes/presentation/themes_store_screen.dart';
import 'package:buddy/src/features/store/presentation/market_screen.dart';
import 'package:buddy/src/features/chats/presentation/chat_page.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:buddy/src/features/settings/presentation/settings_screen.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/app/app_shell.dart';

import '../fake_buddy_service.dart';
import '../features/admin/admin_fixtures.dart' show loadFonts;
import 'package:buddy/src/shared/navigation/app_routes.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_previews_tab.dart';
import 'package:buddy/src/domain/models/room_message.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_memory_tab.dart';
import 'package:buddy/src/features/feed/presentation/home_tab_bar.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/features/account/presentation/account_area.dart';

Future<void> openProfile(WidgetTester tester, {required bool phone}) async {
  if (phone) {
    await tester.tap(
      find.descendant(of: find.byType(HomeTabBar), matching: find.text('You')),
    );
  } else {
    await tester.tap(
      find.descendant(of: find.byType(AppRail), matching: find.text('You')),
    );
  }
  await tester.pumpAndSettle();
}

/// Renders every main screen at phone and desktop sizes and fails on any
/// layout error. Writes screenshots when UI_SHOTS names a directory.
final shots = Platform.environment['UI_SHOTS'];

const sizes = {'phone': Size(390, 844), 'desktop': Size(1440, 900)};

void main() {
  setUpAll(() async {
    // The chat composer creates an audio recorder; tests have no plugin.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        );
    if (shots != null) await loadFonts();
  });
  tearDown(() {
    TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearAllTestValues();
  });

  AppDependencies deps() {
    final d = AppDependencies.withService(FakeBuddyService());
    d.sessionController.setSession(
      const Session(
        accountId: 'me',
        handle: 'test',
        token: 'x',
        privateKey: '',
        publicKey: '',
        homeSpaceId: FakeBuddyService.homeId,
      ),
    );
    return d;
  }

  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({
      'buddy.session':
          '{"account_id":"00000000000000010000000000000001","handle":"test",'
          '"token":"x","private_key":"","public_key":"",'
          '"home_space_id":"00000000000000010000000000000002"}',
    });
  }

  Future<List<String>> capture(
    WidgetTester tester,
    Size size,
    String name,
    Future<void> Function() build,
  ) async {
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final culprit = RegExp(
        r'The relevant error-causing widget was:\s*\n\s*(.*)\n\s*(.*)',
      ).firstMatch(details.toString());
      errors.add(
        '${details.exceptionAsString().split('\n').first}'
        '${culprit == null ? '' : ' @ ${culprit.group(1)} ${culprit.group(2)}'}',
      );
    };
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    try {
      await build();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (shots != null) {
        await expectLater(
          find.byType(MaterialApp).first,
          matchesGoldenFile(Uri.file('$shots/$name.png')),
        );
      }
    } finally {
      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = previous;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
    return errors;
  }

  Widget host(Widget child) => AppSettingsScope(
    controller: AppSettingsController(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
      home: child is Scaffold ? child : Scaffold(body: child),
    ),
  );

  final screens = <String, Widget Function(AppDependencies)>{
    'settings': (d) => SettingsScreen(dependencies: d),
    'messenger': (d) => MessengerPanel(dependencies: d),
    'chat_direct': (d) => ChatPage(
          dependencies: d,
          chat: FakeBuddyService()
              .chats
              .firstWhere((c) => c.direct && !c.saved && !(c.peer?.isAgent ?? false)),
        ),
    'chat_agent': (d) => ChatPage(
          dependencies: d,
          chat: FakeBuddyService()
              .chats
              .firstWhere((c) => c.peer?.isAgent ?? false),
        ),
    'market': (d) => MarketScreen(dependencies: d),
    'my_bots': (d) => AgentsScreen(dependencies: d),
    'market_agents': (d) => MarketScreen(dependencies: d, tab: MarketTab.agents),
    'themes_store': (d) => ThemesStoreScreen(dependencies: d),
    for (final area in AccountArea.values)
      'account_${area.name}': (d) => AccountPanel(dependencies: d, area: area),
    // The space's facility tabs, at the left panel's width.
    for (final tab in ['computer', 'memory', 'previews'])
      'space_$tab': (d) => Scaffold(
        body: Center(
          child: SizedBox(
            width: 210,
            height: 600,
            child: switch (tab) {
              'computer' => SpaceComputerTab(
                dependencies: d,
                spaceId: FakeBuddyService.atlasId,
              ),
              'memory' => SpaceMemoryTab(
                dependencies: d,
                spaceId: FakeBuddyService.atlasId,
              ),
              _ => SpacePreviewsTab(
                dependencies: d,
                spaceId: FakeBuddyService.atlasId,
              ),
            },
          ),
        ),
      ),
    'space_profile': (d) =>
        SpaceProfilePage(dependencies: d, spaceId: FakeBuddyService.atlasId),
    'room_profile': (d) => RoomProfilePage(dependencies: d, roomId: 'a1'),
    'agent_profile': (d) =>
        BotProfilePage(dependencies: d, isAgent: true, botId: 'agent-1'),
    'account_profile': (d) =>
        AccountProfilePage(dependencies: d, accountId: 'u1-0000-0000'),
    'routines': (d) => Scaffold(
      body: RoutinesPanel(
        dependencies: d,
        spaceId: FakeBuddyService.atlasId,
        roomId: 'room-1',
        roomName: 'General',
      ),
    ),
  };

  // A fake service whose Atlas "general" room already holds a conversation.
  FakeBuddyService roomService() {
    final service = FakeBuddyService();
    final t = DateTime(2026, 3, 4, 9, 30);
    RoomMessage msg(
      String id,
      String sender,
      String body,
      int minute, {
      String kind = 'message',
    }) => RoomMessage(
      id: id,
      spaceId: FakeBuddyService.atlasId,
      roomId: 'a1',
      senderId: sender,
      body: body,
      kind: kind,
      createdAt: t.add(Duration(minutes: minute)),
    );
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      msg(
        'm1',
        '00000000000000010000000000000042',
        'Morning team. The onboarding flow is ready for review.',
        0,
      ),
      msg(
        'm2',
        '00000000000000010000000000000001',
        'Nice. @AlphaBot can you size a long with 2% risk?',
        2,
      ),
      msg(
        'm3',
        'bot-alpha',
        'Plan: gather feedback, draft fixes, share with the room.',
        3,
        kind: 'log',
      ),
      msg(
        'm4',
        'bot-alpha',
        'Assigned AssistBot to summarize open threads before standup.',
        4,
      ),
      msg('m5', '00000000000000010000000000000001', 'Perfect, thanks!', 5),
    ];
    return service;
  }

  for (final size in sizes.entries) {
    for (final screen in screens.entries) {
      testWidgets('${size.key} · ${screen.key}', (tester) async {
        final errors = await capture(
          tester,
          size.value,
          '${size.key}_${screen.key}',
          () async {
            await tester.pumpWidget(host(screen.value(deps())));
          },
        );
        expect(errors, isEmpty);
      });
    }

    testWidgets('${size.key} · app flows', (tester) async {
      Future<void> app(
        String name, [
        Future<void> Function()? interact,
        FakeBuddyService? service,
      ]) async {
        await seedSession();
        final errors = await capture(
          tester,
          size.value,
          '${size.key}_$name',
          () async {
            await tester.pumpWidget(
              BuddyApp(
                dependencies: AppDependencies.withService(
                  service ?? FakeBuddyService(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await interact?.call();
            await tester.pumpAndSettle();
          },
        );
        expect(errors, isEmpty, reason: name);
      }

      // Opens Atlas Collective from the home chats list.
      Future<void> openAtlas() async {
        // On a wide screen the chats list is the rail's Chats destination.
        if (find.text('Atlas Collective').evaluate().isEmpty &&
            find.text('Chats').evaluate().isNotEmpty) {
          await tester.tap(find.text('Chats').first);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Atlas Collective').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('general').first);
        await tester.pumpAndSettle();
      }

      Future<void> openMessages() async {
        final nav = appNavigatorKey.currentContext!;
        final deps = tester
            .widget<BuddyApp>(find.byType(BuddyApp))
            .dependencies;
        unawaited(showMessenger(nav, deps));
        await tester.pumpAndSettle();
      }

      final phone = size.key == 'phone';
      await app('feed');
      await app('profile_menu', () => openProfile(tester, phone: phone));
      await app('widgets_library', () async {
        await openProfile(tester, phone: phone);
        final row = find.text('Widgets & windows', skipOffstage: false);
        await tester.scrollUntilVisible(
          row,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row, warnIfMissed: false);
        await tester.pumpAndSettle();
      });
      await app('workspace', openAtlas);
      await app('room', () async {
        await openAtlas();
        await tester.pumpAndSettle();
        if (phone) {
          await tester.tap(find.byIcon(AppIcons.more).first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Rooms and workspace'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('general').first);
        if (phone) {
          await tester.pumpAndSettle();
          // The Chat tab is there only once something is on the room's desk.
          if (find.text('Chat').evaluate().isNotEmpty) await tester.tap(find.text('Chat').last);
        }
      }, roomService());
      await app('menu_wallet', () async {
        await openProfile(tester, phone: phone);
        await tester.tap(find.text('Wallet').first);
      });
      await app('menu_invitations', () async {
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Invites').last);
      });
      await app('messenger', () async {
        await openAtlas();
        await tester.pumpAndSettle();
        if (phone) {
          // The profile menu has no Messages shortcut; phones open chats from Home.
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(HomeTabBar),
              matching: find.text('Chats'),
            ),
          );
        } else {
          await openMessages();
        }
      }, roomService());
      await app('messenger_spaces', () async {
        await openAtlas();
        await tester.pumpAndSettle();
        if (phone) {
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(HomeTabBar),
              matching: find.text('Chats'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.textContaining('Rooms').last);
        } else {
          await openMessages();
          await tester.tap(find.textContaining('Rooms').last);
        }
      }, roomService());
      await app('messenger_chat', () async {
        await openAtlas();
        await tester.pumpAndSettle();
        if (phone) {
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(HomeTabBar),
              matching: find.text('Chats'),
            ),
          );
          await tester.pumpAndSettle();
        } else {
          await openMessages();
        }
        await tester.tap(
          find.descendant(
            of: find.byType(MessengerPanel),
            matching: find.text('Atlas Collective'),
          ).last, // the panel of the messenger sheet (the chats list of Home is another one)
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(MessengerPanel),
            matching: find.text('general'),
          ).last,
        );
      }, roomService());
      // On a phone the feed is the Explore tab (the app opens on Chats).
      Future<void> openFeed() async {
        if (!phone) return;
        await tester.tap(
          find.descendant(
            of: find.byType(HomeTabBar),
            matching: find.text('Explore'),
          ),
        );
        await tester.pumpAndSettle();
      }

      await app('feed_following', () async {
        await openFeed();
        await tester.tap(find.text('More').last);
      });
      // Spaces and Chats: the chats list's filter (a phone's Chats tab).
      await app('feed_spaces', () async {
        // The Rooms filter is a chip of the chats list; on desktop that list is the rail's Chats destination.
        if (!phone) return;
        await tester.tap(find.textContaining('Rooms').first);
      });
      await app('feed_chats', () async {
        await tester.tap(find.text('Chats').first);
      });
      await app('feed_explore', () async {
        await openFeed();
        await tester.enterText(
          find.byKey(const ValueKey('explore-search-field')),
          'a',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      });
      SharedPreferences.setMockInitialValues({});
      final errors = await capture(
        tester,
        size.value,
        '${size.key}_auth',
        () async {
          await tester.pumpWidget(
            BuddyApp(
              dependencies: AppDependencies.withService(FakeBuddyService()),
            ),
          );
          await tester.pumpAndSettle();
        },
      );
      expect(errors, isEmpty, reason: 'auth');
    });
  }
}
