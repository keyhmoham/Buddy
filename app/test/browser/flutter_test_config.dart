import 'dart:async';

/// Browser-only tests (run with `flutter test --platform chrome test/browser`): no deferred app libraries.
Future<void> testExecutable(FutureOr<void> Function() testMain) async => testMain();
