import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/features/gadgets/presentation/gadgets.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

void main() {
  test('the newest surface decides the space; closing it hands it back', () {
    final app = TestApp(FakeTootiService());
    final gadgets = app.read(gadgetsProvider.notifier);
    String space() => app.read(gadgetsProvider).spaceId;

    final workspace = gadgets.lease('atlas');
    expect(space(), 'atlas');
    final chat = gadgets.lease('direct');
    expect(space(), 'direct');

    // The chat over the workspace closes: the workspace has it back.
    chat.release();
    expect(space(), 'atlas');
    chat.release(); // once only
    expect(space(), 'atlas');

    workspace.release();
    expect(space(), '');
  });

  test('releasing a surface under the current one changes nothing', () {
    final app = TestApp(FakeTootiService());
    final gadgets = app.read(gadgetsProvider.notifier);
    String space() => app.read(gadgetsProvider).spaceId;

    final under = gadgets.lease('atlas');
    gadgets.lease('direct');
    under.release();
    expect(space(), 'direct');
  });
}
