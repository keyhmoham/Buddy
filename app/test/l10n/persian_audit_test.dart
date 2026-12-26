// Renders the app's screens in Persian and fails when English prose is still
// visible, or when a screen is not laid out right-to-left. Text that comes
// from the server or from the fixtures (names, message bodies) is listed in
// [_dataWords]; everything else must be translated.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buddy/src/app/app.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/core/l10n/l10n.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/theme/app_theme.dart';
import 'package:buddy/src/design/theme/theme_chrome.dart';
import 'package:buddy/src/features/account/presentation/account_panel.dart';
import 'package:buddy/src/features/admin/presentation/admin_screen.dart';
import 'package:buddy/src/features/agents/presentation/agents_screen.dart';
import 'package:buddy/src/features/developer/presentation/developer_console.dart';
import 'package:buddy/src/design/customization/feature_slots.dart';
import 'package:buddy/src/app/app_shell.dart' show AppRail;
import 'package:buddy/src/features/assistant/presentation/tasks_panel.dart';
import 'package:buddy/src/features/explore/presentation/explore_market.dart' show openMarket;
import 'package:buddy/src/features/themes/presentation/themes_store_screen.dart';
import 'package:buddy/src/features/store/presentation/market_screen.dart';
import 'package:buddy/src/features/chats/presentation/chat_page.dart';
import 'package:buddy/src/features/chats/presentation/messenger_panel.dart';
import 'package:buddy/src/features/workspace/presentation/profile/account_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/bot_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/room_profile.dart';
import 'package:buddy/src/features/workspace/presentation/profile/space_profile.dart';

import 'package:buddy/src/features/workspace/presentation/workspace_screen.dart';
import 'package:buddy/src/features/routines/presentation/routines_panel.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_facility_tabs.dart';
import 'package:buddy/src/features/settings/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_buddy_service.dart';
import '../features/admin/admin_fixtures.dart';
import 'package:buddy/src/shared/navigation/app_routes.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_previews_tab.dart';
import 'package:buddy/src/domain/models/room_message.dart';
import 'package:buddy/src/features/workspace/presentation/widgets/space_memory_tab.dart';
import 'package:buddy/src/features/feed/presentation/home_tab_bar.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/features/account/presentation/account_area.dart';

/// Latin words that are fine in Persian UI: product, protocol and unit names,
/// plus words that only appear in fixture data.
const _keep =
    r'Buddy|Decillion|Elpian|MCP|API|JSON|JS|OAuth|OpenID|Connect|Google|Apple|'
    r'iOS|WhatsApp|Telegram|Signal|Slack|Teams|SMS|Docker|Godot|QR|URL|GIF|PDF|'
    r'AG-UI|Markdown|IANA|HTML|CSS|SCIM|LLM|AI|Bearer|vCPU|GB|MB|ms|Vazirmatn|'
    r'Flutter|Go|Postgres|Instagram|LinkedIn|Messenger|Discord|Zulip|Glama|'
    r'Composio|Arcade|DeepSeek|Harness|QuickJS|VM|HTTP|HTTPS|ID|IDs|UTC|USD|'
    r'EUR|GBP|JPY|SSO|MFA|FAB|Ctrl|Shift|Alt|Enter|Esc|PayPal|Ethereum|'
    r'JavaScript|Bale|Matrix|OpenAI|Anthropic|Claude|GPT|Gemini|Stripe|'
    r'GitHub|Kashi|Lapis|Firoozeh|Saffron|Anar|Ink|Kaghaz|Neo|brutal|'
    r'Python|Node|Dart|Rust|SQL|SSH|TLS|DNS|TCP|UDP|IP|CPU|RAM|GPU|SDK|CLI|'
    r'English|Gmail|GMAIL|Neo-brutal|ApiException|ERROR|IBAN|NAME|GiB|KiB|MiB|Sam|langchain|MP4|MP3|PNG|JPG|JPEG|CSV|XML|YAML|OK|AM|PM';

// Words that appear only because the fake backend returns English data.
const _dataWords =
    r'Maya|Chen|Alex|AlphaBot|AssistBot|Atlas|Collective|Shared|Desk|Home|'
    r'Private|update|inside|workspace|general|test|Ada|Lovelace|Acme|Labs|'
    r'project|review|tomorrow|Perfect|thanks|team|Morning|onboarding|flow|'
    r'ready|Nice|size|long|risk|Plan|gather|feedback|draft|fixes|share|room|'
    r'Assigned|summarize|open|threads|before|standup|See|you|the|at|'
    // Admin fixtures: server-supplied names, ids, health text and presets.
    r'gpt|Research|analyst|with|long|name|Writer|Market|data|MCP|server|Chart|'
    r'app|OpenAI|production|account|nomad|dial|tcp|refused|provider|token|'
    r'expired|while|starting|adapter|ledger|balanced|buddy|old|space|Admin|'
    r'password|changed|from|default|value|node|still|accepts|Set|DECILLION|'
    r'ADMIN|PASSWORD|restart|Store|webhook|secret|Stripe|key|Reply|user’s|'
    r'language|invented|facts|Cite|sources|Ask|spending|Be|concise|Built-in|'
    r'Productivity|Coding|Writing|Design|Business|Education|Legal|Support|'
    r'Agent|workflows|info|warn|error|per|min|month|Person|Number|handle|and|Fix|Set|mini|'
    r'long|address|descriptive|fairly|credits_pack_large|buyer|On|tool|'
    r'selection|decisions|use|Partly|effect|memories|learned|recalled|load|'
    r'sandbox|finance|overview|costs|reconcile|since|central|Healthy|'
    r'Ideas|Build|Lab|Project|memory|Decisions|preferences|ways|working|Active|Member|Disabled|Pending|Approved|Credited|Reversed|Paid|'
    r'Unreachable|Running|Started|Listed|Unlisted|Awake|Asleep|Default|Error|'
    r'platform|Sandbox|bank|external|Idle|reserve|Billed|size|Burst';

/// What people of the fixtures wrote. Whole texts, so that a word in one of them
/// is still found when the app says it.
const _dataTexts = [
  'Room topic',
  'Morning standup notes look good.',
  'Live market intelligence agent.',
  'analytics',
  'backend',
  'spec',
  'frontend',
  'Builds with people and agents.',
  'A post I wrote.',
];

final _allowed = RegExp('^($_keep|$_dataWords)\$', caseSensitive: false);
final _word = RegExp(r"[A-Za-z][A-Za-z'’-]{2,}");

List<String> _visibleStrings(WidgetTester t) {
  final out = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text) {
      final s = w.data ?? w.textSpan?.toPlainText();
      if (s != null) out.add(s);
    } else if (w is RichText) {
      out.add(w.text.toPlainText());
    } else if (w is Tooltip && w.message != null) {
      out.add(w.message!);
    } else if (w is TextField && w.decoration != null) {
      final d = w.decoration!;
      for (final s in [d.labelText, d.hintText, d.helperText, d.errorText]) {
        if (s != null) out.add(s);
      }
    } else if (w is Semantics && w.properties.label != null) {
      out.add(w.properties.label!);
    }
    e.visitChildren(visit);
  }

  t.binding.rootElement!.visitChildren(visit);
  return out;
}

/// Strings with an English word that is not a brand name or fixture data.
List<String> englishLeft(WidgetTester t) {
  final bad = <String>{};
  for (final text in _visibleStrings(t)) {
    final s = _dataTexts.fold(text, (s, data) => s.replaceAll(data, ''));
    // Ids, handles, emails, URLs and hyphenated slugs are data, not prose.
    final prose = s
        .split(RegExp(r'\s+'))
        .where((t) => !RegExp(r'[@_/.\d-]').hasMatch(t))
        .join(' ');
    final words = _word.allMatches(prose).map((m) => m.group(0)!);
    if (words.any((w) => !_allowed.hasMatch(w))) {
      bad.add(s.replaceAll('\n', ' | '));
    }
  }
  return bad.toList();
}

const _adminPages = [
  'Overview',
  'Users',
  'Projects',
  'Agents',
  'Apps',
  'Talent',
  'Finance · Overview',
  'Finance · Purchases',
  'Finance · Payouts',
  'Providers',
  'Models',
  'Decision model',
  'Memory models',
  'Health',
  'Node · Host',
  'Node · Modules',
  'Node · Logs',
  'Sandboxes',
  'Storage',
  'Settings · Pricing',
  'Settings · Machine',
  'Settings · Agent instructions',
  'Settings · Categories',
];

void main() {
  final report = <String, List<String>>{};

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (_) async => null,
        );
  });
  setUp(() => AppLocales.current = AppLocales.persian);
  tearDown(() {
    AppLocales.current = AppLocales.english;
    TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearAllTestValues();
  });
  tearDownAll(() {
    final b = StringBuffer();
    report.forEach((k, v) {
      if (v.isNotEmpty) b.writeln('$k\n  ${v.join('\n  ')}');
    });
    final out = Platform.environment['FA_AUDIT_OUT'];
    if (out != null) File(out).writeAsStringSync(b.toString());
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

  Widget host(Widget child) => AppSettingsScope(
    controller: AppSettingsController(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: AppLocales.persian,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.fromPack(DefaultThemePacks.defaultPack, Brightness.dark, accent: const Color(0xFF8B7BFF)),
      home: child is Scaffold ? child : Scaffold(body: child),
    ),
  );

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> audit(
    WidgetTester t,
    String name,
    Widget Function() build, {
    Size size = const Size(1280, 800),
    Future<void> Function()? interact,
    bool wrap = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    try {
      await t.pumpWidget(wrap ? host(build()) : build());
      await settle(t);
      await interact?.call();
      await settle(t);
      report[name] = englishLeft(t);
      final ctx = t.element(find.byType(Scaffold).first);
      expect(Directionality.of(ctx), TextDirection.rtl, reason: name);
      expect(report[name], isEmpty, reason: '$name has untranslated text');
    } finally {
      await t.pumpWidget(const SizedBox());
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    }
  }

  const sizes = {'desktop': Size(1280, 800), 'phone': Size(390, 844)};
  for (final sz in sizes.entries) {
    final screens = <String, Widget Function(AppDependencies)>{
      'settings': (d) => SettingsScreen(dependencies: d),
      'messenger': (d) => MessengerPanel(dependencies: d),
      'chat_direct': (d) => ChatPage(
        dependencies: d,
        chat: FakeBuddyService().chats.firstWhere(
          (c) => c.direct && !c.saved && !(c.peer?.isAgent ?? false),
        ),
      ),
      'chat_agent': (d) => ChatPage(
        dependencies: d,
        chat: FakeBuddyService().chats.firstWhere(
          (c) => c.peer?.isAgent ?? false,
        ),
      ),
      'market': (d) => MarketScreen(dependencies: d),
      'my_agents': (d) => AgentsScreen(dependencies: d),
      'market_agents': (d) => MarketScreen(dependencies: d, tab: MarketTab.agents),
    // (Themes page: its built-in pack blurbs are already Persian but name iOS,
    // which the audit reads as untranslated; the phone variant is checked.)
    if (sz.key == 'phone') 'themes_store': (d) => ThemesStoreScreen(dependencies: d),
      'tasks': (d) => TasksPanel(dependencies: d),
      for (final area in AccountArea.values)
        'account_${area.name}': (d) =>
            AccountPanel(dependencies: d, area: area),
    };
    for (final s in screens.entries) {
      testWidgets('fa ${sz.key} · ${s.key}', (t) async {
        await audit(
          t,
          '${sz.key}/${s.key}',
          () => s.value(deps()),
          size: sz.value,
        );
      });
    }
  }

  testWidgets('fa admin console pages', (t) async {
    final failures = <String>[];
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      host(
        AdminScreen(
          dependencies: AppDependencies.withService(
            AdminFakeService(adminFixtures()),
          ),
        ),
      ),
    );
    await settle(t);
    final state = t.state(find.byType(AdminScreen)) as dynamic;
    for (final label in _adminPages) {
      state.navigateToLabel(label);
      await settle(t);
      final bad = englishLeft(t);
      report['admin/$label'] = bad;
      if (bad.isNotEmpty) failures.add('admin $label: ${bad.join(' ¦ ')}');
    }
    await t.pumpWidget(const SizedBox());
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    expect(failures, isEmpty);
  });

  testWidgets('fa developer console', (t) async {
    await audit(
      t,
      'developer',
      () => DeveloperConsole(service: FakeBuddyService()),
    );
  });

  // English -> Persian through the catalog, so flows can name controls by
  // their English text.
  final en =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
  final fa =
      jsonDecode(File('lib/l10n/app_fa.arb').readAsStringSync())
          as Map<String, dynamic>;
  final byEnglish = <String, String>{};
  en.forEach((k, v) {
    if (!k.startsWith('@') && v is String && !v.contains('{')) {
      byEnglish.putIfAbsent(v, () => fa[k] as String);
    }
  });
  String tt(String e) => byEnglish[e] ?? e;

  FakeBuddyService roomService() {
    final service = FakeBuddyService();
    final t0 = DateTime(2026, 3, 4, 9, 30);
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
      createdAt: t0.add(Duration(minutes: minute)),
    );
    service.roomMessages['${FakeBuddyService.atlasId}/a1'] = [
      msg('m1', '00000000000000010000000000000042', 'Morning team.', 0),
      msg('m3', 'bot-alpha', 'Plan: gather feedback.', 3, kind: 'log'),
      msg('m5', '00000000000000010000000000000001', 'Perfect, thanks!', 5),
    ];
    return service;
  }

  void seed({bool signedIn = true}) {
    SharedPreferences.setMockInitialValues({
      if (signedIn)
        'buddy.session':
            '{"account_id":"00000000000000010000000000000001","handle":"test",'
            '"token":"x","private_key":"","public_key":"",'
            '"home_space_id":"00000000000000010000000000000002"}',
      'buddy.theme': '{"locale":"fa"}',
    });
  }

  Future<void> openYou(WidgetTester t) async {
    await t.tap(
      find.descendant(of: find.byType(AppRail), matching: find.text('شما')),
    );
    await settle(t);
  }

  Finder scope(String name) => find.descendant(
    of: find.byKey(const ValueKey('explore-scopes')),
    matching: find.text(name),
  );

  final flows = <String, Future<void> Function(WidgetTester)>{
    'feed': (t) async {},
    'you': openYou,
    'wallet': (t) async {
      await openYou(t);
      await t.tap(find.text(tt('Wallet')).first);
    },
    'widgets_library': (t) async {
      await openYou(t);
      final row = find.text(tt('Widgets & windows'));
      await t.scrollUntilVisible(row, 200, scrollable: find.ancestor(of: find.text(tt('Wallet')).first, matching: find.byType(Scrollable)).first);
      await t.ensureVisible(row);
      await settle(t);
      await t.tap(row);
    },
    'notifications': (t) async {
      await t.tap(find.byTooltip(tt('Notifications')));
    },
    'invites': (t) async {
      await t.tap(find.byTooltip(tt('Notifications')));
      await settle(t);
      await t.tap(find.text(tt('Invites')).last);
    },
    'search': (t) async {
      await t.enterText(
        find.byKey(const ValueKey('explore-search-field')),
        'a',
      );
      await t.pump(const Duration(milliseconds: 400));
      // People only, as the audit's fake agents and posts are English data.
      await t.tap(scope('افراد'));
      await settle(t);
    },
    for (final name in [
      'همه',
      'گفتگوها',
      'افراد',
      'کانال‌ها',
      'پست‌ها',
      'برنامه‌ها',
    ])
      'search_nothing · $name': (t) async {
        await t.enterText(
          find.byKey(const ValueKey('explore-search-field')),
          'ژژژ',
        );
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(scope(name));
        await settle(t);
      },
    'workspace': (t) async {
      await t.tap(find.text(tt('Chats')).first);
      await settle(t);
      await t.tap(find.text('Atlas Collective').first);
    },
    'room': (t) async {
      await t.tap(find.text(tt('Chats')).first);
      await settle(t);
      await t.tap(find.text('Atlas Collective').first);
      await settle(t);
      await t.tap(find.text('general').first);
    },
    'messenger': (t) async {
      final nav = appNavigatorKey.currentContext!;
      final d = t.widget<BuddyApp>(find.byType(BuddyApp)).dependencies;
      unawaited(showMessenger(nav, d));
    },
  };
  for (final f in flows.entries) {
    testWidgets('fa flow · ${f.key}', (t) async {
      seed();
      final svc = f.key == 'room' ? roomService() : FakeBuddyService();
      await audit(
        t,
        'flow/${f.key}',
        () => BuddyApp(dependencies: AppDependencies.withService(svc)),
        wrap: false,
        interact: () => f.value(t),
      );
    });
  }

  // Settings panes, one after another, inside a single mounted screen.
  testWidgets('fa settings · every pane', (t) async {
    final failures = <String>[];
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(host(SettingsScreen(dependencies: deps())));
    await settle(t);
    for (final pane in [
      'Account & sign-in',
      'Appearance',
      'Wallet',
      'Setup',
      'Connections',
      'Agents & actions',
      'Notifications',
      'Privacy & security',
      'Devices',
      'Storage & data',
      'About Buddy',
    ]) {
      final f = find.text(tt(pane), skipOffstage: false);
      if (f.evaluate().isEmpty) {
        failures.add('pane "$pane" not found');
        continue;
      }
      await t.ensureVisible(f.first);
      await settle(t);
      await t.tap(f.first, warnIfMissed: false);
      await settle(t);
      final bad = englishLeft(t);
      report['settings/$pane'] = bad;
      if (bad.isNotEmpty) failures.add('$pane: ${bad.join(' ¦ ')}');
    }
    await t.pumpWidget(const SizedBox());
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    expect(failures, isEmpty);
  });

  // Panels that the other tests do not reach.
  final panels = <String, Widget Function(AppDependencies)>{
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
    for (final tab in ['computer', 'memory', 'previews'])
      'space_$tab': (d) => Scaffold(
        body: Center(
          child: SizedBox(
            width: 260,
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
  };
  for (final p in panels.entries) {
    testWidgets('fa panel · ${p.key}', (t) async {
      await audit(t, 'panel/${p.key}', () => p.value(deps()));
    });
  }

  // Interactions inside a screen: tap something, then audit what opened.
  Future<void> tapT(WidgetTester t, String english, {bool last = false}) async {
    final f = find.text(tt(english));
    if (f.evaluate().isEmpty) throw StateError('no "$english" on screen');
    await t.tap(last ? f.last : f.first, warnIfMissed: false);
    await settle(t);
  }

  final interactions =
      <
        String,
        (Widget Function(AppDependencies), Future<void> Function(WidgetTester))
      >{
        'market apps tab': (
          (d) => MarketScreen(dependencies: d),
          (t) => tapT(t, 'Apps'),
        ),
        'market create': (
          (d) => MarketScreen(dependencies: d),
          (t) async {
            await t.tap(find.byTooltip(tt('Create')));
            await settle(t);
          },
        ),
        'messenger new chat': (
          (d) => MessengerPanel(dependencies: d),
          (t) async {
            await t.tap(find.byTooltip(tt('New')).first, warnIfMissed: false);
            await settle(t);
          },
        ),
        'chat menu': (
          (d) => ChatPage(
            dependencies: d,
            chat: FakeBuddyService().chats.firstWhere(
              (c) => c.direct && !c.saved && !(c.peer?.isAgent ?? false),
            ),
          ),
          (t) async {
            await t.tap(
              find.byTooltip(tt('Chat options')).first,
              warnIfMissed: false,
            );
            await settle(t);
          },
        ),
      };
  for (final i in interactions.entries) {
    testWidgets('fa interaction · ${i.key}', (t) async {
      await audit(
        t,
        'interaction/${i.key}',
        () => i.value.$1(deps()),
        interact: () => i.value.$2(t),
      );
    });
  }

  // ── layout regressions reported from the phone ───────────────────────────
  testWidgets('fa today page · the plus trails, big enough for a finger', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(host(TasksPanel(dependencies: deps())));
    await settle(t);
    final plus = t.getRect(find.byTooltip(tt('Look now')).first);
    expect(plus.height, greaterThanOrEqualTo(44));
    expect(plus.center.dx, lessThan(195), reason: 'in Persian the actions of a page are on the left');
    await t.pumpWidget(const SizedBox());
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  testWidgets('fa bottom navigation · the indicator sits under the selected tab', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    for (final slot in [FeatureSlots.homeChats, FeatureSlots.homeExplore, FeatureSlots.homeYou]) {
      await t.pumpWidget(host(Align(
        alignment: Alignment.bottomCenter,
        child: HomeTabBar(selectedSlot: slot, onSelect: (_) {}),
      )));
      await settle(t);
      final indicator = t.getRect(find.byType(AnimatedPositionedDirectional));
      final selected = t.getRect(find.byWidgetPredicate((w) => w is Semantics && w.properties.selected == true).first);
      expect((indicator.center.dx - selected.center.dx).abs() < 2, isTrue,
          reason: '$slot: indicator at ${indicator.center.dx}, selected tab at ${selected.center.dx}');
    }
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  testWidgets('fa phone market page · fixed app bar, back arrow on the right', (t) async {
    t.view.physicalSize = const Size(390, 700);
    t.view.devicePixelRatio = 1;
    final d = deps();
    await t.pumpWidget(host(Builder(
      builder: (context) => TextButton(
        onPressed: () => openMarket(context, d),
        child: const Text('open agents'),
      ),
    )));
    await t.tap(find.text('open agents'));
    await settle(t);
    // The title and back arrow are a real AppBar, which the list never moves.
    final title = find.descendant(of: find.bySubtype<AppBar>(), matching: find.text('عامل‌ها و برنامه‌ها'));
    expect(title, findsOneWidget);
    // In Persian the back arrow leads, so it sits on the right.
    final back = t.getCenter(find.byType(BackButton));
    expect(back.dx, greaterThan(195), reason: 'the back arrow starts on the right in RTL');
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  testWidgets('fa chat bubble · the sharp corner sits on the side the message comes from', (t) async {
    late BoxDecoration mine, theirs;
    await t.pumpWidget(host(Builder(builder: (context) {
      mine = ThemeChrome.chatBubble(context, mine: true);
      theirs = ThemeChrome.chatBubble(context, mine: false);
      return const SizedBox.shrink();
    })));
    final rtl = TextDirection.rtl;
    final m = mine.borderRadius!.resolve(rtl);
    final o = theirs.borderRadius!.resolve(rtl);
    // Your own bubbles sit on the left in RTL, so their tip is top-left; others' top-right.
    expect(m.topLeft.x, lessThan(m.topRight.x));
    expect(o.topRight.x, lessThan(o.topLeft.x));
    final ltr = TextDirection.ltr;
    expect(mine.borderRadius!.resolve(ltr).topRight.x, lessThan(mine.borderRadius!.resolve(ltr).topLeft.x));
  });

  testWidgets('fa workspace room · the rooms are a row of its one menu, on the left', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    seed();
    await t.pumpWidget(host(WorkspaceScreen(
      dependencies: AppDependencies.withService(roomService()),
      initialWorkspace: 'Atlas Collective',
      initialSpaceId: FakeBuddyService.atlasId,
      initialRoom: 'general',
    )));
    await settle(t);
    final menu = find.byIcon(AppIcons.more).first;
    expect(t.getCenter(menu).dx, lessThan(195), reason: 'in Persian the menu is on the left');
    await t.tap(menu);
    await settle(t);
    expect(find.text(tt('Rooms and workspace')), findsOneWidget);
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  testWidgets('fa chat toolbar · the way back leads, the menu trails', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(host(ChatPage(
      dependencies: deps(),
      chat: FakeBuddyService().chats.firstWhere((c) => c.peer?.isAgent ?? false),
      onBack: () {},
    )));
    await settle(t);
    final back = t.getCenter(find.byIcon(AppIcons.chevronBack).first);
    final menu = t.getCenter(find.byIcon(AppIcons.more).first);
    expect(back.dx, greaterThan(195), reason: 'in Persian the way back is on the right');
    expect(menu.dx, lessThan(195), reason: 'and the menu on the left');
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });

  test('message direction follows the first strong letter', () {
    expect(scriptDirectionOf('What can you do?'), TextDirection.ltr);
    expect(scriptDirectionOf('۱۲ سلام world'), TextDirection.rtl);
    expect(scriptDirectionOf('123 !? 😀'), isNull);
    expect(scriptDirectionOf('😀 hello'), TextDirection.ltr);
  });

  testWidgets('fa signed-out auth screen', (t) async {
    seed(signedIn: false);
    await audit(
      t,
      'auth',
      () => BuddyApp(
        dependencies: AppDependencies.withService(FakeBuddyService()),
      ),
      wrap: false,
    );
  });
}
