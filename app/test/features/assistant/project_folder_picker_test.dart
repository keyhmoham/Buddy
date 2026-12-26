import 'package:buddy/l10n/app_localizations.dart';
import 'package:buddy/src/shared/app_dependencies.dart';
import 'package:buddy/src/features/assistant/presentation/shared_folders_panel.dart';
import 'package:buddy/src/design/widgets/overlay_panels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_buddy_service.dart';

class _Service extends FakeBuddyService {
  final calls = <Map<String, dynamic>>[];

  @override
  Future<dynamic> invokeAction(
    String namespace,
    String action, {
    Map<String, dynamic> body = const {},
    Duration? timeout,
    bool anonymous = false,
  }) async {
    if (namespace == 'spaces' && action == 'sandbox_files') {
      calls.add(body);
      return {
        'ok': true,
        'items': body['path'] == ''
            ? [
                {'type': 'dir', 'name': 'appui'},
                {'type': 'dir', 'name': 'elpian'},
                {'type': 'file', 'name': 'a.txt'},
              ]
            : <Map<String, dynamic>>[],
      };
    }
    return super.invokeAction(namespace, action, body: body, timeout: timeout);
  }
}

void main() {
  testWidgets('picker is a phone sheet: no project or access choice, always read+write', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final service = _Service();
    final deps = AppDependencies.withService(service);
    Map<String, dynamic>? result;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showAppPicker<Map<String, dynamic>>(
              context: context,
              builder: (_) => ProjectFolderPicker(dependencies: deps, space: 'sp1'),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.byType(SegmentedButton<String>), findsNothing);
    expect(find.text('appui'), findsOneWidget);
    expect(find.text('a.txt'), findsNothing);
    expect(service.calls.single['space'], 'sp1');
    await tester.tap(find.text('appui'));
    await tester.pumpAndSettle();
    expect(find.text('Attach appui'), findsOneWidget);
    await tester.tap(find.text('Attach appui'));
    await tester.pumpAndSettle();
    expect(result, {'space': 'sp1', 'path': 'appui', 'access': 'write'});
  });
}
