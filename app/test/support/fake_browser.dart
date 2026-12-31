import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/app/router/app_router.dart';
import 'package:tooti/src/core/platform/browser_history.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';

import '../fake_tooti_service.dart';
import 'test_app.dart';

/// A browser around the app: it has an address, a list of visited pages and a
/// back button, and follows what the app says like a real one does.
class FakeBrowser implements BrowserHistory {
  FakeBrowser(this.tester, {String address = '/', this.size = phone}) : _entries = [(address, null)];

  static const phone = Size(390, 844), tablet = Size(800, 1100), desktop = Size(1440, 900);

  final WidgetTester tester;
  final List<(String, Object?)> _entries;
  int _at = 0;
  Size size;

  String get address => _entries[_at].$1;

  /// Every address of its history, up to the one shown.
  List<String> get visited => [for (final (address, _) in _entries.take(_at + 1)) address];

  /// How many pages the forward button leads to.
  int get ahead => _entries.length - 1 - _at;

  @override
  Object? get kept => _entries[_at].$2;

  @override
  void travel(int pages) => scheduleMicrotask(() => _go(_at + pages));

  /// Opens the app at the address: the first time, or again as a reload does.
  Future<TestApp> open({
    FakeTootiService? service,
    MessengerRepository? messengers,
    bool signedIn = true,
    List<Override> overrides = const [],
  }) async {
    SharedPreferences.setMockInitialValues(
      signedIn
          ? {
              'tooti.session':
                  '{"account_id":"00000000000000010000000000000001","handle":"test","token":"x","private_key":"",'
                  '"public_key":"","home_space_id":"00000000000000010000000000000002"}',
            }
          : {},
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, _follow);
    final app = TestApp(
      service ?? FakeTootiService(),
      messengers: messengers,
      overrides: [browserHistoryProvider.overrideWithValue(this), ...overrides],
    );
    tester.view.physicalSize = size;
    await tester.pumpWidget(app.app);
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> resize(Size to) async {
    tester.view.physicalSize = size = to;
    await tester.pumpAndSettle();
  }

  Future<void> back() => _press(-1);
  Future<void> forward() => _press(1);

  /// Types [to] in the address bar of the running app, as a link in it does.
  Future<void> type(String to) async {
    _entries
      ..removeRange(_at + 1, _entries.length)
      ..add((to, null));
    await _go(_at + 1);
    await tester.pumpAndSettle();
  }

  Future<void> _press(int pages) async {
    await _go(_at + pages);
    await tester.pumpAndSettle();
  }

  Future<void> _go(int to) async {
    if (to < 0) throw StateError('The browser left the app from ${_entries.first.$1}');
    if (to >= _entries.length) throw StateError('Nothing is ahead');
    _at = to;
    final (address, state) = _entries[to];
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': address, 'state': state}),
      ),
      (_) {},
    );
  }

  Future<Object?> _follow(MethodCall call) async {
    if (call.method != 'routeInformationUpdated') return null;
    final said = call.arguments as Map<Object?, Object?>;
    final entry = ('${said['uri']}', said['state']);
    if (said['replace'] == true) {
      _entries[_at] = entry;
    } else {
      _entries
        ..removeRange(_at + 1, _entries.length)
        ..add(entry);
      _at++;
    }
    return null;
  }
}
