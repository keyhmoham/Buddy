import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/storage/legacy_name_migration.dart';

void main() {
  test('old-name settings move to the new name, new ones win, others stay', () async {
    SharedPreferences.setMockInitialValues({
      'buddy.session': '{"a":1}',
      'buddy.theme': 'old',
      'tooti.theme': 'new',
      'buddy.push.enabled': true,
      'buddy.find.sources': ['a', 'b'],
      'other.key': 'x',
    });
    final prefs = await SharedPreferences.getInstance();
    await migrateLegacyAppName(prefs);
    expect(prefs.getString('tooti.session'), '{"a":1}');
    expect(prefs.getString('tooti.theme'), 'new');
    expect(prefs.getBool('tooti.push.enabled'), true);
    expect(prefs.getStringList('tooti.find.sources'), ['a', 'b']);
    expect(prefs.getString('other.key'), 'x');
    expect(prefs.getKeys().where((k) => k.startsWith('buddy.')), isEmpty);
    await migrateLegacyAppName(prefs); // idempotent
    expect(prefs.getString('tooti.session'), '{"a":1}');
  });
}
