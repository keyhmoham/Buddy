import 'package:buddy/src/data/repositories/notify_prefs.dart';
import 'package:buddy/src/features/settings/data/my_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';
import '../../support/test_app.dart';

/// Keeps what is chosen, until it is told to refuse.
class _Node extends FakeBuddyService {
  bool refuses = false;

  @override
  Future<void> updateMetadata(List<Map<String, dynamic>> patch) =>
      refuses ? Future.error(StateError('refused')) : super.updateMetadata(patch);

  @override
  Future<Map<String, dynamic>> notifyPrefs() async => {
    'categories': {'calls': false, 'messages': true},
    'muted_peers': ['p1'],
  };

  @override
  Future<Map<String, dynamic>> notifySet({required String category, required bool enabled}) =>
      refuses ? Future.error(StateError('refused')) : Future.value(const {});
}

void main() {
  test('a choice shows at once and is kept; a refused one goes back and says so', () async {
    final node = _Node();
    final app = TestApp(node);
    app.container.listen(myPreferencesProvider, (_, _) {});
    await app.read(myPreferencesProvider.future);
    final mine = app.read(myPreferencesProvider.notifier);

    final sent = mine.choose('density', 'compact');
    expect(app.read(myPreferencesProvider).value!.chosen['density'], 'compact');
    await sent;
    app.container.invalidate(myPreferencesProvider);
    expect((await app.read(myPreferencesProvider.future)).chosen['density'], 'compact', reason: 'the node has it');

    node.refuses = true;
    await expectLater(app.read(myPreferencesProvider.notifier).choose('density', 'wide'), throwsStateError);
    expect(app.read(myPreferencesProvider).value!.chosen['density'], 'compact');
  });

  test('a kind of notification turned off shows everywhere, and comes back when the node refuses', () async {
    final node = _Node();
    final app = TestApp(node)..signIn();
    app.container.listen(notifyPrefsProvider, (_, _) {});
    final prefs = await app.read(notifyPrefsProvider.future);
    expect(prefs.off, {'calls'});
    expect(prefs.mutedPeers, {'p1'});

    await app.read(notifyPrefsProvider.notifier).setKind('messages', on: false);
    expect(app.read(notifyPrefsProvider).value!.off, {'calls', 'messages'});
    node.refuses = true;
    await expectLater(app.read(notifyPrefsProvider.notifier).setKind('calls', on: true), throwsStateError);
    expect(app.read(notifyPrefsProvider).value!.off, {'calls', 'messages'});
  });
}
