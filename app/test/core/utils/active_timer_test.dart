import 'package:buddy/src/core/utils/active_timer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('polls while visible, sleeps in the background, runs once on return', (tester) async {
    var n = 0;
    final t = ActiveTimer.periodic(const Duration(seconds: 1), (_) => n++);
    await tester.pump(const Duration(seconds: 3));
    expect(n, 3);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(seconds: 5));
    expect(n, 3, reason: 'a hidden app does not poll');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(n, 4, reason: 'one catch-up run on return');
    await tester.pump(const Duration(seconds: 2));
    expect(n, 6);
    t.cancel();
    await tester.pump(const Duration(seconds: 3));
    expect(n, 6);
  });

}
