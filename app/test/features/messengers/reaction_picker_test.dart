import 'package:buddy/l10n/app_localizations.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/reaction_choices.dart';
import 'package:buddy/src/shared/widgets/reaction_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, ReactionChoices choices, {Set<String> mine = const {}}) async {
    final picked = <String>[];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ReactionPicker(choices: Future.value(choices), mine: mine, onPick: picked.add),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('any emoji: quick six, then the whole keyboard with a search', (tester) async {
    final picked = await pump(tester, const ReactionChoices());
    expect(find.byKey(const ValueKey('react-👍')), findsOneWidget);
    expect(find.byKey(const ValueKey('react-🦄')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('react-more')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('react-search')), 'unicorn');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-🦄')));
    expect(picked, ['🦄']);
  });

  testWidgets('a restricted chat offers its own set only, spelled its way', (tester) async {
    const set = ['👎', '❤', '🔥', '🥰', '👏', '😁', '🤔', '🤯'];
    final picked = await pump(tester, const ReactionChoices(any: false, allowed: set), mine: {'❤️'});
    expect(find.byKey(const ValueKey('react-👍')), findsNothing);
    expect(find.byKey(const ValueKey('react-🤯')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('react-❤')));
    expect(picked, ['❤']);
    await tester.tap(find.byKey(const ValueKey('react-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('react-search')), findsNothing);
    for (final e in set) {
      expect(find.byKey(ValueKey('react-$e')), findsOneWidget);
    }
  });

  testWidgets('no more button when the quick row already holds everything', (tester) async {
    await pump(tester, const ReactionChoices(any: false, allowed: ['👍', '❤️']));
    expect(find.byKey(const ValueKey('react-more')), findsNothing);
  });

  testWidgets('a chat with reactions off says so', (tester) async {
    await pump(tester, const ReactionChoices(enabled: false));
    expect(find.text('Reactions are turned off in this chat.'), findsOneWidget);
  });

  test('the node answer and the caps read the same way', () {
    final c = ReactionChoices.fromJson({
      'reaction': true,
      'any_emoji': false,
      'allowed_reactions': ['❤'],
    });
    expect((c.enabled, c.any), (true, false));
    expect(c.quick, ['❤']);
    final d = ReactionChoices.fromCaps(const BridgedCaps(reaction: true));
    expect((d.enabled, d.any, d.hasMore), (true, true, true));
  });
}
