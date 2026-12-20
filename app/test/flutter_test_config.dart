import 'dart:async';

import 'package:buddy/src/core/deferred/deferred_libraries.dart';
import 'package:buddy/src/shared/pet/pet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file: the app's deferred libraries are loaded
/// once, in the real zone. Loaded inside a test's fake-async zone instead,
/// the runtime's cached load would never complete for the tests after it.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadDeferredLibraries();
  // A creature breathes for ever, which would keep every screen with one on
  // it from settling; the pet's own tests switch its motion back on.
  Pet.motionEnabled = false;
  // Every chat composer (the assistant's, always open on Home) creates an audio recorder; tests have no such plugin.
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.llfbandit.record/messages'),
    (_) async => null,
  );
  await testMain();
}
