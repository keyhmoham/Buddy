import 'dart:async';

import 'dart:io';

import 'package:buddy/src/data/repositories/messenger_repository.dart';
import 'package:buddy/src/design/widgets/glass_surface.dart';
import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/features/messengers/presentation/chat/message_ops.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'themed.dart';

void main() {
  test('no bottom sheet is opened bare: every one goes through the shared helper', () {
    final bare = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('design/widgets/adaptive_sheet.dart')) continue;
      if (RegExp(r'showModalBottomSheet|showBottomSheet\(').hasMatch(f.readAsStringSync())) bare.add(f.path);
    }
    expect(bare, isEmpty, reason: 'a bare sheet has no background; use showAppSheet');
  });

  for (final dark in [false, true]) {
    testWidgets('the forward picker and the disappearing timer sit on the app sheet surface (dark: $dark)', (
      tester,
    ) async {
      final api = FakeMessengerApi()
        ..chatList = [chatOf(id: 'a', title: 'Alpha'), chatOf(id: 'b', title: 'Beta', activity: 2)];
      final repo = MessengerRepository(api);
      await repo.refreshChats();
      late BuildContext ctx;
      await tester.pumpWidget(
        themedHost(
          themePacks.first,
          dark,
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      unawaited(pickForwardTarget(ctx, repo, repo.chats.first));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('forward-search')), findsOneWidget);
      expect(
        find.ancestor(of: find.byKey(const ValueKey('forward-search')), matching: find.byType(GlassSurface)),
        findsOneWidget,
      );
      Navigator.of(ctx, rootNavigator: true).pop();
      await tester.pumpAndSettle();

      unawaited(pickDisappear(ctx, const BridgedCaps(setDisappear: true, disappearingMs: [86400000]), 0));
      await tester.pumpAndSettle();
      expect(find.text('After 24 hours'), findsOneWidget);
      expect(find.ancestor(of: find.text('After 24 hours'), matching: find.byType(GlassSurface)), findsWidgets);
      Navigator.of(ctx, rootNavigator: true).pop();
      await tester.pumpAndSettle();
      repo.dispose();
    });
  }
}
