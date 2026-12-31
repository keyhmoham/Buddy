import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/network/session_store.dart';
import 'package:tooti/src/features/auth/presentation/auth_screen.dart';
import 'package:tooti/src/features/chats/presentation/chat_page.dart';
import 'package:tooti/src/features/settings/presentation/settings_screen.dart';

import '../../fake_tooti_service.dart';
import '../../support/fake_browser.dart';
import '../../support/test_app.dart';

const _maya = '/chats/00000000000000010000000000000042';

/// A node whose company sign-in always works.
class _Company extends FakeTootiService {
  final handoffs = <String>[];

  @override
  Future<Session> ssoComplete(String handoff) async {
    handoffs.add(handoff);
    if (handoff == 'old') throw StateError('used before');
    return TestApp.someone;
  }
}

void main() {
  Future<void> signIn(WidgetTester tester, TestApp app) async {
    app.signIn();
    await tester.pumpAndSettle();
  }

  testWidgets('a link opened while signed out is there after signing in, and back does not show the sign-in page', (
    tester,
  ) async {
    final browser = FakeBrowser(tester, address: '$_maya?from=mail');
    final app = await browser.open(signedIn: false);
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(Uri.parse(browser.address).path, '/login');
    expect(Uri.parse(browser.address).queryParameters, {'from': '$_maya?from=mail'});

    await signIn(tester, app);
    expect(find.byType(AuthScreen), findsNothing);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(browser.visited, ['$_maya?from=mail']);
  });

  testWidgets('the way there survives turning to making an account', (tester) async {
    final browser = FakeBrowser(tester, address: '/settings/appearance');
    final app = await browser.open(signedIn: false);
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(Uri.parse(browser.address).path, '/signup');
    expect(browser.visited, hasLength(1));
    await signIn(tester, app);
    expect(browser.visited, ['/settings/appearance']);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('signing out leads to the sign-in page, and the next person starts at the start', (tester) async {
    final browser = FakeBrowser(tester, address: '/settings/account');
    final app = await browser.open();
    app.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(browser.address, '/login');
    await signIn(tester, app);
    expect(browser.address, '/chats');
  });

  testWidgets('a page of the app does not open for someone who signed out by going back', (tester) async {
    final browser = FakeBrowser(tester, size: FakeBrowser.desktop);
    final app = await browser.open();
    await browser.type(_maya);
    app.signOut();
    await tester.pumpAndSettle();
    await browser.back();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byType(ChatPage), findsNothing);
    expect(Uri.parse(browser.address).path, '/login');
  });

  testWidgets('a company sends the person back to where they were going', (tester) async {
    final node = _Company();
    final browser = FakeBrowser(tester, address: '/sso/complete?handoff=h1&return=${Uri.encodeComponent(_maya)}');
    await browser.open(service: node, signedIn: false);
    expect(node.handoffs, ['h1']);
    expect(browser.visited, [_maya]);
    expect(find.byType(ChatPage), findsOneWidget);
  });

  testWidgets('a handoff that is too old leaves the person at the sign-in page', (tester) async {
    final node = _Company();
    final browser = FakeBrowser(tester, address: '/sso/complete?handoff=old');
    await browser.open(service: node, signedIn: false);
    expect(browser.visited, ['/login']);
    expect(find.byType(AuthScreen), findsOneWidget);
  });

  for (final (name, from) in [
    ('another site', 'https://evil.example/chats'),
    ('another site without its scheme', '//evil.example'),
    ('the sign-in page itself', '/login?from=/login'),
  ]) {
    testWidgets('a link to the sign-in page cannot lead on to $name', (tester) async {
      final browser = FakeBrowser(tester, address: '/login?from=${Uri.encodeComponent(from)}');
      final app = await browser.open(signedIn: false);
      await signIn(tester, app);
      expect(browser.visited, ['/chats']);
    });
  }

  for (final page in ['/pricing', '/how-it-works']) {
    testWidgets('anyone may read $page', (tester) async {
      final browser = FakeBrowser(tester, address: page);
      await browser.open(signedIn: false);
      expect(browser.address, page);
      expect(find.byType(AuthScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
