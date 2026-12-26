
import 'package:buddy/src/app/app_shell.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/features/explore/presentation/explore_results.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/src/features/conversation/presentation/widgets/room_chat.dart';
import 'package:buddy/src/app/app.dart';
import 'package:buddy/src/features/workspace/presentation/workspace_screen.dart';
import 'package:buddy/src/features/chats/presentation/chat_page.dart';
import 'package:buddy/src/design/layout/app_layout.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/features/settings/presentation/settings_screen.dart';
import 'package:buddy/src/design/widgets/glass_surface.dart';

import 'fake_buddy_service.dart';
import 'package:buddy/src/domain/models/room_message.dart';
import 'package:buddy/src/features/explore/presentation/explore_search_header.dart';
import 'package:buddy/src/features/feed/presentation/home_tab_bar.dart';

void main() {
  tearDown(() {
    TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearAllTestValues();
  });

  /// Opens Atlas Collective from the home chats list (expand the space, then
  /// open a room — that jumps into the workspace).
  Future<void> openAtlas(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atlas Collective').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('general').first);
    await tester.pumpAndSettle();
  }

  /// Opens a place of the app from the rail of a wide window.
  Future<void> openFromRail(WidgetTester tester, String name) async {
    await tester.tap(
      find.descendant(of: find.byType(AppRail), matching: find.text(name)),
    );
    await tester.pumpAndSettle();
  }

  /// Opens the You tab of a phone.
  Future<void> openYouTab(WidgetTester tester) async {
    await tester.tap(
      find.descendant(of: find.byType(HomeTabBar), matching: find.text('You')),
    );
    await tester.pumpAndSettle();
  }

  /// Seed a logged-in session so the shell mounts the feed instead of the
  /// auth screen. The app runs against the deterministic fake service, so the
  /// UI renders real-shaped backend data with no network.
  Future<void> seedSession() async {
    SharedPreferences.setMockInitialValues({
      'buddy.session':
          '{"account_id":"00000000000000010000000000000001","handle":"test",'
          '"token":"x","private_key":"","public_key":"",'
          '"home_space_id":"00000000000000010000000000000002"}',
    });
  }

  AppDependencies app() => AppDependencies.withService(FakeBuddyService());

  testWidgets('shows the auth screen before login', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    expect(find.text('Log in'), findsWidgets);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Buddy'), findsOneWidget);
  });

  testWidgets('lands on the search feed when a session exists', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    expect(find.text('Global'), findsNothing);
    expect(find.text('People'), findsNothing);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Search or ask Buddy'), findsOneWidget);

    // Large desktop: the feed is the supporting pane, Buddy the flexible
    // pane on its right. Chats are a destination, not a third column.
    // Beside the feed the assistant has its chat; its desk joins it only once something is on the desk.
    expect(find.text('Decillion assistant desk'), findsNothing);
    expect(find.text('Message the assistant'), findsWidgets);
    final feedPane = find.ancestor(
      of: find.text('Discover'),
      matching: find.byType(AppPane),
    );
    expect(tester.getSize(feedPane.first).width, greaterThan(280));
    expect(tester.getSize(feedPane.first).width, lessThan(420));
    final buddyPane = find.ancestor(
      of: find.text('Message the assistant'),
      matching: find.byType(AppPane),
    );
    expect(
      tester.getTopLeft(buddyPane.first).dx,
      greaterThan(tester.getTopLeft(feedPane.first).dx),
    );
    expect(find.text('Maya Chen'), findsNothing);
    expect(find.text('Open a workspace or start a new one'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
      findsOneWidget,
    );

    // Explore shows the newest of what the person follows.
    expect(
      find.text('Private update inside the Home workspace.'),
      findsOneWidget,
    );
  });

  testWidgets('phone home bottom nav switches assistant, chats, explore, you', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    Finder navLabel(String label) => find.descendant(
      of: find.byType(HomeTabBar),
      matching: find.text(label),
    );

    // Phones land on Chats; the assistant is not a tab (it is the round button beside them), so the pill is
    // Chats, Explore, You.
    expect(find.text('Maya Chen'), findsOneWidget);
    expect(find.text('Message the assistant'), findsNothing);
    final capsule = tester.getRect(
      find
          .descendant(
            of: find.byType(HomeTabBar),
            matching: find.byType(GlassSurface),
          )
          .first,
    );
    expect(capsule.width, lessThan(320));
    expect(capsule.left, greaterThanOrEqualTo(0));
    expect(capsule.right, lessThanOrEqualTo(390));
    expect(navLabel('Chats'), findsOneWidget);
    expect(navLabel('Explore'), findsOneWidget);
    expect(navLabel('You'), findsOneWidget);
    expect(navLabel('Assistant'), findsNothing);
    final order = [
      for (final label in ['Chats', 'Explore', 'You'])
        tester.getCenter(navLabel(label)).dx,
    ];
    expect(order, [...order]..sort(), reason: 'Chats is the leftmost tab');

    await tester.tap(navLabel('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Search or ask Buddy'), findsOneWidget);
    // Under the field: what waits for the person, the places to discover, and
    // the newest of what they follow.
    expect(find.text('Discover'), findsOneWidget);
    for (final place in ['Channels', 'Mini apps', 'Agents & apps', 'Themes']) {
      expect(find.text(place), findsOneWidget, reason: place);
    }
    expect(
      find.text('Private update inside the Home workspace.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(navLabel('You'));
    await tester.pumpAndSettle();
    // The Store lives in Explore now, not on the You tab.
    expect(find.text('Store'), findsNothing);
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Invitations'), findsNothing);
    // Settings is merged into the You tab: its sections are the page.
    expect(find.byTooltip('Settings'), findsNothing);
    expect(find.text('Appearance'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Invites'), findsOneWidget);
    await tester.tap(find.text('Invites'));
    await tester.pumpAndSettle();
    expect(find.text('No invitations'), findsOneWidget);
    // Dismiss the notifications sheet via its barrier.
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    // The pinned widgets are a row of the You tab.
    await tester.scrollUntilVisible(
      find.text('Widgets & windows'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Widgets & windows'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pinned widgets'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  /// Types into the Explore page's own search field and waits out the debounce.
  Future<void> searchExplore(WidgetTester tester, String text) async {
    await tester.enterText(
      find.byKey(const ValueKey('explore-search-field')),
      text,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  Finder inScopes(String text) => find.descendant(
    of: find.byType(ExploreSearchHeader),
    matching: find.text(text),
    // The chips scroll sideways; one off the edge is still in the tree.
    skipOffstage: false,
  );
  Finder inResults(String text) => find.descendant(
    of: find.byType(ExploreResults),
    matching: find.text(text),
  );

  testWidgets('the Explore page searches Buddy in place, one scope at a time', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    final service = FakeBuddyService();
    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ExploreResults), findsNothing);
    await searchExplore(tester, 'a');
    expect(find.byType(ExploreResults), findsOneWidget);
    // The Ask Buddy row leads the answers.
    expect(find.byKey(const ValueKey('explore-ask-row')), findsOneWidget);

    await tester.tap(inScopes('People'));
    await tester.pumpAndSettle();
    expect(inResults('maya'), findsOneWidget);

    await tester.tap(inScopes('Chats'));
    await tester.pumpAndSettle();
    expect(inResults('Maya Chen'), findsOneWidget);

    // Spaces are among the chats, agents among the apps.
    expect(inResults('Atlas Collective'), findsOneWidget);

    await tester.ensureVisible(inScopes('Apps'));
    await tester.tap(inScopes('Apps'));
    await tester.pumpAndSettle();
    expect(inResults('AlphaBot'), findsOneWidget);

    await searchExplore(tester, 'home');
    await tester.ensureVisible(inScopes('Posts'));
    await tester.tap(inScopes('Posts'));
    await tester.pumpAndSettle();
    expect(
      inResults('Private update inside the Home workspace.'),
      findsOneWidget,
    );
    expect(service.postSearches.last, ('home', true));

    // Cancel puts the resting page back.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(ExploreResults), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a space found in Explore opens it, a chat opens the chat', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await searchExplore(tester, 'a');
    await tester.tap(inScopes('Chats'));
    await tester.pumpAndSettle();
    await tester.tap(inResults('Maya Chen'));
    await tester.pumpAndSettle();
    // It opens beside the results, which stay where they were.
    expect(find.text('Message'), findsWidgets);
    expect(
      find.byWidgetPredicate((w) => w is ChatPage && w.chat.title == 'Maya Chen'),
      findsOneWidget,
    );
    await tester.tap(inResults('Atlas Collective'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomChat), findsNothing, reason: 'the workspace opens on its feed');
  });

  testWidgets('a tablet has the rail, and Explore alone beside it', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    expect(find.byType(HomeTabBar), findsNothing);
    await openFromRail(tester, 'Explore');
    expect(tester.getSize(find.byType(AppRail)).width, 84);
    // No room for two pages: a chat found here covers them.
    expect(find.text('Message the assistant'), findsNothing);
    await searchExplore(tester, 'maya');
    await tester.tap(inResults('Maya Chen').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChatPage), findsOneWidget);
    expect(tester.getSize(find.byType(ChatPage)).width, greaterThan(700));
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving a workspace returns to the chats list', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openAtlas(tester);
    expect(find.byType(RoomChat), findsOneWidget, reason: 'the general room, its desk only once something is on it');
    expect(find.byTooltip('Switch workspace'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Spaces'),
      ),
      findsNothing,
    );

    // The gadgets edge tab is there only when some gadget can be shown (none here).
    expect(find.byTooltip('Gadgets'), findsNothing);

    // Leaving the workspace is the rail's Explore: back to Explore and the assistant.
    await tester.tap(find.descendant(of: find.byType(AppRail), matching: find.text('Explore')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkspaceScreen), findsNothing);
    expect(find.text('Search or ask Buddy'), findsOneWidget);
    expect(find.descendant(of: find.byType(ExploreSearchHeader), matching: find.text('Ask')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('new workspace hall room shows its own feed and the composer', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New room or group'));
    await tester.pumpAndSettle();

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogField, 'New Alpha');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    // The hall room of the new workspace must show its own (empty) feed —
    // not the global feed — and the post composer.
    expect(find.text('No posts in this workspace yet.'), findsOneWidget);
    expect(find.text('Write a post for this workspace…'), findsOneWidget);
    expect(find.text('Shipped the onboarding polish with AssistBot.'), findsNothing);
  });

  testWidgets('new workspace has no bots until added', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New room or group'));
    await tester.pumpAndSettle();
    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogField, 'New Alpha');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomChat), findsNothing, reason: 'the workspace opens on its feed');

    // Switch the library to the Agents tab.
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.bot).first);
    await tester.pumpAndSettle();

    // A fresh workspace must not come with agents by default.
    expect(find.text('Add agent'), findsOneWidget);
    expect(find.text('AssistBot'), findsNothing);
  });

  testWidgets('room chat mentions a workspace agent and triggers it', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    // Opening Atlas lands on its general room (its desk, then its chat).
    await openAtlas(tester);
    expect(find.byType(RoomChat), findsOneWidget, reason: 'the general room, its desk only once something is on it');

    // Open the mention picker and mention AssistBot.
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mention an agent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AssistBot'));
    await tester.pumpAndSettle();
    expect(find.text('@AssistBot'), findsOneWidget);

    // Sending the message keeps the structured mention attached.
    final composerField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Message general',
    );
    await tester.enterText(composerField, 'Please summarize the room notes');
    await tester.tap(find.byIcon(AppIcons.send));
    await tester.pumpAndSettle();
    expect(find.textContaining('Please summarize the room notes'), findsOneWidget);
  });

  testWidgets('You has the wallet; the places of Explore open pages', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openFromRail(tester, 'You');
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Developer API'), findsOneWidget);
    expect(find.text('Store'), findsNothing);
    expect(find.text('Hire talent'), findsNothing);
    // Messages is a workspace-desk entry, not the feed's.
    expect(find.text('Messages'), findsNothing);

    await openFromRail(tester, 'Explore');
    await tester.tap(find.text('Agents & apps'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.bySubtype<AppBar>(), matching: find.text('Agents & apps')),
      findsOneWidget,
    );
    expect(find.byTooltip('Create'), findsOneWidget);
  });

  testWidgets('the phone Chats tab has a button to connect messengers', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('connect-messengers'));
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explore rests on its places, and searches in place', (
    tester,
  ) async {
    // The chat composer creates an audio recorder; tests have no plugin.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        );
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Search or ask Buddy'), findsOneWidget);
    expect(find.byType(ExploreResults), findsNothing);
    // Typing turns it into the results page, with the scopes; Cancel brings
    // the resting page back.
    await searchExplore(tester, 'a');
    expect(find.byType(ExploreResults), findsOneWidget);
    expect(find.text('Discover'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);

    // Each place opens a page of its own.
    Future<void> open(String place, String title) async {
      await tester.tap(find.text(place));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.bySubtype<AppBar>(),
          matching: find.text(title),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await open('Agents & apps', 'Agents & apps');
    await open('Themes', 'Themes');

    // Every followed post is a page of its own, behind More.
    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.bySubtype<AppBar>(),
        matching: find.text('Following'),
      ),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  testWidgets('the You tab on mobile has no Store card', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    // Mobile: the You tab is the settings hub, with Wallet and Developer API.
    await openYouTab(tester);
    expect(find.text('Store'), findsNothing);
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Developer API'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile profile menu opens the responsive admin console', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openYouTab(tester);
    await tester.scrollUntilVisible(
      find.text('Admin console'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    // Lift the row clear of the floating tab bar before tapping it.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Admin console'), findsOneWidget);

    await tester.tap(find.text('Admin console'));
    await tester.pumpAndSettle();
    // On phones the app bar names the current admin page.
    expect(find.text('What needs attention'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Admin console'),
      ),
      findsOneWidget,
    );
    expect(find.text('Users'), findsWidgets);
    expect(find.text('Projects'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile menu hides the admin console from non-admins', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      BuddyApp(
        dependencies: AppDependencies.withService(
          FakeBuddyService(admin: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openYouTab(tester);
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Admin console'), findsNothing);
  });

  testWidgets('You of a wide window opens its pages beside the list', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openFromRail(tester, 'You');
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Developer API'), findsOneWidget);
    expect(find.text('Mode'), findsOneWidget, reason: 'Appearance is open');
    await tester.tap(find.text('Notifications').first);
    await tester.pumpAndSettle();
    expect(find.text('Wallet'), findsOneWidget, reason: 'the list stays');
    expect(find.text('Mode'), findsNothing);
    expect(find.text('Quiet hours'), findsOneWidget);
  });

  testWidgets('room chat renders attachments and offers an attach button', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    // Seed a document attachment in the Atlas "general" room (upload + message).
    final doc = await service.uploadFile(
      FakeBuddyService.atlasId,
      roomId: 'a1',
      name: 'quarterly-report.pdf',
      mime: 'application/pdf',
      bytes: Uint8List.fromList(List.generate(900, (i) => i % 256)),
    );
    await service.sendRoomMessage(
      FakeBuddyService.atlasId,
      'a1',
      'See attached',
      attachments: [doc.id],
    );

    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();

    await openAtlas(tester);

    // The message body and the attached document preview render.
    expect(find.text('See attached'), findsOneWidget);
    expect(find.text('quarterly-report.pdf'), findsOneWidget);
    expect(find.textContaining('tap to open'), findsOneWidget);

    // The composer has one attach button; the mention picker is behind it.
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    expect(find.text('Mention an agent'), findsOneWidget);
  });

  testWidgets('workspace left panel classifies uploaded attachments', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    await service.uploadFile(
      FakeBuddyService.atlasId,
      roomId: 'a1',
      name: 'chart.png',
      mime: 'image/png',
      bytes: Uint8List.fromList(List.generate(400, (i) => i % 256)),
    );
    await service.uploadFile(
      FakeBuddyService.atlasId,
      roomId: 'a1',
      name: 'voice-note.mp3',
      mime: 'audio/mpeg',
      bytes: Uint8List.fromList(List.generate(300, (i) => i % 256)),
    );
    await service.uploadFile(
      FakeBuddyService.atlasId,
      roomId: 'a1',
      name: 'notes.txt',
      mime: 'text/plain',
      bytes: Uint8List.fromList(List.generate(200, (i) => i % 256)),
    );

    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();

    await openAtlas(tester);
    // The workspace's panel (rooms, files, agents) is the Library flyout now.
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();

    // Docs tab shows the text file.
    await tester.tap(find.byIcon(AppIcons.fileText));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);

    // Media tab shows the image.
    await tester.tap(find.byIcon(AppIcons.images));
    await tester.pumpAndSettle();
    expect(find.text('chart.png'), findsOneWidget);

    // Audio tab shows the voice note.
    await tester.tap(find.byIcon(AppIcons.audioLines));
    await tester.pumpAndSettle();
    expect(find.text('voice-note.mp3'), findsOneWidget);
  });

  testWidgets('agent profile renders real backend data and wired action', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openAtlas(tester);

    // Open the Agents tab (Atlas has AssistBot installed).
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.bot).first);
    await tester.pumpAndSettle();

    // Open AssistBot's profile.
    await tester.tap(find.text('AssistBot').first);
    await tester.pumpAndSettle();

    // Real profile data is rendered: header title, the Agent runtime section
    // title, the installs stat label and the wired action button (AssistBot is
    // already installed in the Atlas workspace).
    expect(find.text('AssistBot'), findsWidgets);
    expect(find.text('Runtime'), findsOneWidget);
    expect(find.text('Installs'), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
  });

  testWidgets('search scopes agents to the workspace vs the whole platform', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openAtlas(tester);
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();

    // Open the search/discover panel (the left panel's search button).
    await tester.tap(find.byTooltip('Find rooms'));
    await tester.pumpAndSettle();
    expect(find.text('In Atlas Collective'), findsOneWidget);
    expect(find.text('Explore Buddy'), findsOneWidget);

    // In-workspace Agents section → only the space's agent (AssistBot), not the
    // global AlphaBot.
    await tester.tap(find.widgetWithText(Tab, 'Agents'));
    await tester.pumpAndSettle();
    expect(find.text('Results from Atlas Collective workspace'), findsOneWidget);
    expect(find.text('AssistBot'), findsWidgets);

    // Switch to the global Explore tab, Agents section → the platform agent
    // appears.
    await tester.tap(find.text('Explore Buddy'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Agents'));
    await tester.pumpAndSettle();
    expect(find.text('Discover across the platform'), findsOneWidget);
    expect(find.text('AlphaBot'), findsWidgets);
  });

  testWidgets('buddy logs render as collapsible sections in the room', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    final now = DateTime.now();
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      RoomMessage(
        id: 'm1',
        spaceId: FakeBuddyService.atlasId,
        roomId: 'a1',
        senderId: '00000000000000015c00dfede113ae2e',
        body: 'Ready.',
        createdAt: now,
      ),
      RoomMessage(
        id: 'm2',
        spaceId: FakeBuddyService.atlasId,
        roomId: 'a1',
        senderId: '00000000000000015c00dfede113ae2e',
        body: '## Execution Plan\n1. Inspect the workspace',
        kind: 'log',
        createdAt: now.add(const Duration(seconds: 1)),
      ),
    ];

    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();
    await openAtlas(tester);

    // The log renders as a collapsed section header, not a chat bubble.
    expect(find.text('Plan'), findsOneWidget);
    expect(find.textContaining('Execution Plan'), findsNothing);

    // Expanding the section reveals the log body.
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Execution Plan'), findsOneWidget);
  });

  testWidgets('room chat shows a working-agent indicator with the agent name', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      RoomMessage(
        id: 'm1',
        spaceId: FakeBuddyService.atlasId,
        roomId: 'a1',
        senderId: '00000000000000010000000000000099',
        body: 'hello',
        createdAt: DateTime.now(),
      ),
    ];
    // The backend reports that the dev agent is currently working.
    service.workingAgent = 'dev';

    // A working agent's indicator animates indefinitely (in the chats list
    // too), so pump fixed durations instead of pumpAndSettle, which never
    // settles while the animation repeats.
    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    // With an agent working, Home's creature animates too: fixed pumps, not pumpAndSettle.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(
      find.descendant(
        of: find.byType(AppRail),
        matching: find.text('Chats'),
      ),
    );
    // A working agent animates in the list too (a working chip), so settle by fixed pumps, not pumpAndSettle.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('Atlas Collective').first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    // The space expands with an AnimatedSize; give that animation a frame to
    // start and finish before tapping the room inside it.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('general').first);
    // The feed's panels animate out before the workspace opens, then the
    // workspace panes animate in. The working indicator repeats, so this
    // cannot use pumpAndSettle.
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      if (find.textContaining('dev').evaluate().isNotEmpty) break;
    }

    expect(find.textContaining('dev'), findsOneWidget);
    expect(find.textContaining('working'), findsOneWidget);

    // When the agent finishes (backend clears the signal), the indicator goes.
    service.workingAgent = '';
    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('working'), findsNothing);
  });

  testWidgets('proxy messages render an open-on-the-desk button', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      RoomMessage(
        id: 'm1',
        spaceId: FakeBuddyService.atlasId,
        roomId: 'a1',
        senderId: '00000000000000015c00dfede113ae2e',
        body:
            '🔗 **Landing Page** is now live on the gateway.\n\nOpen it: /v1/proxy/0000000000000001626f3df602aaad3d/',
        createdAt: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();
    await openAtlas(tester);

    expect(find.textContaining('Landing Page'), findsOneWidget);
    expect(find.text('Open on the desk'), findsOneWidget);
  });

  testWidgets('message designer sends a designed message to the room chat', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final service = FakeBuddyService();
    await tester.pumpWidget(
      BuddyApp(dependencies: AppDependencies.withService(service)),
    );
    await tester.pumpAndSettle();
    await openAtlas(tester);

    // Open the designer from the composer's "+" menu.
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Design a message'));
    await tester.pumpAndSettle();
    expect(find.text('Design a message'), findsWidgets);

    // Author markdown and send it to the chat.
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      '## Hello\n\n- point one\n- point two',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to chat'));
    await tester.pumpAndSettle();

    // The designed message is now in the chat, rendered as rich content.
    expect(find.textContaining('Hello'), findsWidgets);
    expect(find.text('point one'), findsWidgets);
    expect(find.text('point two'), findsWidgets);
  });
}
