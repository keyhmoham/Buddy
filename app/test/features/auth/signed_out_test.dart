import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fake_buddy_service.dart';
import '../../support/find_parts.dart';
import '../../support/test_app.dart';

/// The sign-in page stands in place of the whole app, above its navigator.
/// What it opens has to work all the same.
void main() {
  for (final (name, size) in [('phone', const Size(390, 844)), ('desktop', const Size(1440, 900))]) {
    testWidgets('$name: a forgotten password asks for the email and takes the code', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TestApp(FakeBuddyService()).app);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Reset password'), findsWidgets);
      await tester.enterText(fieldNamed('Email').last, 'ada@example.com');

      // Back closes what is open, not the app.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Reset password'), findsNothing);
      expect(find.text('Forgot password?'), findsOneWidget);
    });
  }
}
