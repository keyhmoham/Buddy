import 'dart:typed_data';

import 'package:buddy/src/features/explore/explore_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buddy/src/features/rooms/presentation/widgets/room_chat.dart';
import 'package:buddy/src/app.dart';
import 'package:buddy/src/features/home/presentation/workspace_screen.dart';
import 'package:buddy/src/core/layout/app_layout.dart';
import 'package:buddy/src/features/search_feed/presentation/search_feed_screen.dart';
import 'package:buddy/src/app_dependencies.dart';
import 'package:buddy/src/data/models/space.dart';
import 'package:buddy/src/features/settings/presentation/settings_screen.dart';
import 'package:buddy/src/shared/widgets/glass_surface.dart';
import 'package:buddy/src/shared/widgets/profile_menu.dart';
import 'package:buddy/src/shared/widgets/workspace_header.dart';

import 'fake_buddy_service.dart';
import 'home_nav.dart';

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
        of: find.byType(NavigationRail),
        matching: find.text('Chats'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atlas Collective').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('general').first);
    await tester.pumpAndSettle();
  }

  /// Profile avatar (desktop only; phones use You): the navigation rail's, or the workspace header's.
  Finder profileAvatar() => find.byWidgetPredicate(
  (w) => w is Tooltip && (w.message == '@test' || w.message == WorkspaceHeader.profileTooltip),
);

  /// Opens the phone You tab (replaces the app-bar avatar on compact widths).
  Future<void> openYouTab(WidgetTester tester) async {
    await showHomeNav(tester);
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
    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Search Buddy, or ask…'), findsOneWidget);

    // Large desktop: the feed is the supporting pane, Buddy the flexible
    // pane on its right. Chats are a destination, not a third column.
    // Beside the feed the assistant has its chat; its desk joins it only once something is on the desk.
    expect(find.text('Decillion assistant desk'), findsNothing);
    expect(find.text('Message Decillion assistant…'), findsWidgets);
    final feedPane = find.ancestor(
      of: find.text('Following'),
      matching: find.byType(AppPane),
    );
    expect(tester.getSize(feedPane.first).width, greaterThan(280));
    expect(tester.getSize(feedPane.first).width, lessThan(420));
    final buddyPane = find.ancestor(
      of: find.text('Message Decillion assistant…'),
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
        of: find.byType(NavigationRail),
        matching: find.text('Chats'),
      ),
      findsOneWidget,
    );

    // Explore rests as a search page: posts are on the Following page, not on the landing.
    expect(find.text('Private update inside the Home workspace.'), findsNothing);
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

    // Phones land on Chats; the assistant is not a tab (it opens from Explore and its button), so the pill is
    // Chats, Explore, You.
    expect(find.text('Maya Chen'), findsOneWidget);
    expect(find.text('Message Decillion assistant…'), findsNothing);
    await showHomeNav(tester);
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

    await showHomeNav(tester);
    await tester.tap(navLabel('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Search Buddy, or ask…'), findsOneWidget);
    // The resting page is a minimal search page: no feed under it.
    expect(find.byKey(const ValueKey('explore-assistant')), findsOneWidget);
    expect(
      find.text('Private update inside the Home workspace.'),
      findsNothing,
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

    // Avatar is gone on phones; widgets library owns the top-right corner.
    expect(profileAvatar(), findsNothing);
    expect(find.byTooltip('Widgets & windows'), findsOneWidget);
    await tester.tap(find.byTooltip('Widgets & windows'));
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

    await tester.tap(inScopes('Spaces'));
    await tester.pumpAndSettle();
    expect(inResults('Atlas Collective'), findsOneWidget);

    await tester.ensureVisible(inScopes('Agents'));
    await tester.tap(inScopes('Agents'));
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
    expect(find.text('Message Maya Chen…'), findsOneWidget);
    // The chat opened from Explore is a modal over it.
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();

    await tester.tap(inScopes('Spaces'));
    await tester.pumpAndSettle();
    await tester.tap(inResults('Atlas Collective'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomChat), findsNothing, reason: 'the workspace opens on its feed');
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
        of: find.byType(NavigationRail),
        matching: find.text('Spaces'),
      ),
      findsNothing,
    );

    // The gadgets edge tab is there only when some gadget can be shown (none here).
    expect(find.byTooltip('Gadgets'), findsNothing);

    // Leaving the workspace is the rail's Home: back to Explore and the assistant.
    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('Home')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkspaceScreen), findsNothing);
    expect(find.text('Search Buddy, or ask…'), findsOneWidget);
    expect(find.descendant(of: find.byType(ExploreSearchHeader), matching: find.text('Ask')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(NavigationRail),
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
        of: find.byType(NavigationRail),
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
        of: find.byType(NavigationRail),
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
    await tester.tap(find.byIcon(Icons.smart_toy_outlined).first);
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
    await tester.tap(find.byIcon(Icons.alternate_email_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Mention an agent'), findsOneWidget);
    await tester.tap(find.text('AssistBot'));
    await tester.pumpAndSettle();
    expect(find.text('@AssistBot'), findsOneWidget);

    // Sending the message keeps the structured mention attached.
    final composerField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Message room…',
    );
    await tester.enterText(composerField, 'Please summarize the room notes');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Please summarize the room notes'), findsOneWidget);
  });

  testWidgets('profile menu has the wallet; Explore suggestions open pages', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await tester.tap(profileAvatar());
    await tester.pumpAndSettle();
    // On a wide screen the avatar opens a short account menu: Wallet and the developer shortcut.
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Developer API'), findsOneWidget);
    expect(find.text('Store'), findsNothing);
    expect(find.text('Hire talent'), findsNothing);
    // Messages is a workspace-desk entry, not the feed's.
    expect(find.text('Messages'), findsNothing);

    // Close the popup, then open the agents page from Explore's suggestions.
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse agents'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.bySubtype<AppBar>(), matching: find.text('Agents')),
      findsOneWidget,
    );
    expect(find.byTooltip('Publish'), findsOneWidget);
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

  testWidgets('Explore starts as a minimal search page with shortcuts', (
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

    // Nothing but the assistant, the field and a few shortcuts.
    expect(find.byKey(const ValueKey('explore-assistant')), findsOneWidget);
    expect(find.text('Search Buddy, or ask anything'), findsOneWidget);
    expect(find.text('Trending agents'), findsNothing);
    expect(find.byType(ExploreResults), findsNothing);
    expect(
      find.text('Private update inside the Home workspace.'),
      findsNothing,
    );
    // Typing turns it into the results page, with the scopes; clearing
    // brings the resting page back.
    await searchExplore(tester, 'a');
    expect(find.byType(ExploreResults), findsOneWidget);
    expect(find.byKey(const ValueKey('explore-assistant')), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('explore-assistant')), findsOneWidget);

    // A shortcut can scope the search.
    await tester.tap(find.text('Find a chat'));
    await tester.pumpAndSettle();
    expect(find.byType(ExploreResults), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Apps and Themes open their own pages.
    Future<void> open(String chip, String title) async {
      await tester.tap(find.text(chip));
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

    await open('Browse apps', 'Apps');
    await open('Themes', 'Themes');

    // Following is a page of its own now.
    await tester.tap(find.widgetWithText(ActionChip, 'Following'));
    await tester.pumpAndSettle();
    expect(
      find.text('Private update inside the Home workspace.'),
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

  testWidgets('workspace header opens the profile popup on the feed', (
    tester,
  ) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    // The rail has the profile avatar; tapping opens the account menu.
    await tester.tap(profileAvatar());
    await tester.pumpAndSettle();
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('Developer API'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget, reason: "only the rail's own Settings destination");
    expect(find.text('Messages'), findsNothing);
  });

  testWidgets('workspace profile menu omits Messages', (tester) async {
    await seedSession();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(BuddyApp(dependencies: app()));
    await tester.pumpAndSettle();

    await openAtlas(tester);
    await tester.tap(profileAvatar().first);
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsNothing);
    expect(find.text('Wallet'), findsOneWidget);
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

    // The composer exposes an attach button (and the mention picker still
    // works alongside it).
    expect(find.byTooltip('Attach file'), findsOneWidget);
    expect(find.byTooltip('Mention an agent'), findsOneWidget);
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
    await tester.tap(find.byIcon(Icons.description_outlined));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);

    // Media tab shows the image.
    await tester.tap(find.byIcon(Icons.perm_media_outlined));
    await tester.pumpAndSettle();
    expect(find.text('chart.png'), findsOneWidget);

    // Audio tab shows the voice note.
    await tester.tap(find.byIcon(Icons.graphic_eq_rounded));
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
    await tester.tap(find.byIcon(Icons.smart_toy_outlined).first);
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
        of: find.byType(NavigationRail),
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
      if (find.text('dev').evaluate().isNotEmpty) break;
    }

    expect(find.text('dev'), findsOneWidget);
    expect(find.text('working'), findsOneWidget);

    // When the agent finishes (backend clears the signal), the indicator goes.
    service.workingAgent = '';
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('working'), findsNothing);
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
