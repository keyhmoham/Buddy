import 'package:buddy/l10n/app_localizations.dart';
import 'package:buddy/src/design/tokens/app_icons.dart';
import 'package:buddy/src/design/widgets/adaptive_sheet.dart';
import 'package:buddy/src/features/messengers/presentation/mini_app/mini_app_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

bool _told = false;
void Function(String, Object?)? _emit;
final _sent = <String>[];

Widget _frame({
  Key? key,
  required String url,
  required void Function(String type, Object? data) onEvent,
  required void Function(void Function(String type, Object? data) send) onReady,
  required void Function({required bool loading, String? error}) onStatus,
  required Future<void> Function(Uri url) openExternal,
  required Color background,
}) {
  _emit = onEvent;
  onReady((t, d) => _sent.add(t));
  if (!_told) {
    _told = true;
    onStatus(loading: false);
  }
  return const SizedBox.expand(key: ValueKey('frame'));
}

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  setUp(() {
    _sent.clear();
    _emit = null;
    _told = false;
  });

  testWidgets('the page opens in a bottom sheet and closes without freezing', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext ctx;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold(body: Text('home'));
          },
        ),
      ),
    );
    // The sheet, with the stand-in frame.
    final done = showAdaptiveSheet<void>(
      ctx,
      alwaysExpandable: true,
      dragFromContent: false,
      isDismissible: false,
      surface: (c, r, content) => Material(child: content),
      body: MiniAppPage(
        title: 'Bot',
        signedUrl: 'https://a.b/#tgWebAppData=x',
        openExternal: (_) async {},
        inSheet: true,
        frameBuilder: _frame,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('frame')), findsOneWidget);
    expect(find.text('Bot'), findsOneWidget);

    // The page asks to close: the sheet goes, the app answers again.
    _emit!('web_app_close', null);
    await tester.pumpAndSettle();
    await done;
    expect(find.byKey(const ValueKey('frame')), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the close button and a confirmed close both end it', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext ctx;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold(body: Text('home'));
          },
        ),
      ),
    );
    unawaited2(
      Navigator.of(ctx).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              MiniAppPage(title: 'Bot', signedUrl: 'https://a.b/', openExternal: (_) async {}, frameBuilder: _frame),
        ),
      ),
    );
    await tester.pumpAndSettle();
    _emit!('web_app_setup_closing_behavior', {'need_confirmation': true});
    await tester.pump();
    await tester.tap(find.byIcon(AppIcons.close));
    await tester.pumpAndSettle();
    // Asked once, not forever.
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Leave')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('frame')), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });
}

void unawaited2(Future<void> f) {}
