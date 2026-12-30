import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The platform's name comes from the node (Brand), so a text that people read
/// must not spell it. Texts kept in code as English lookup keys or passed
/// through `Brand.say` are counted in [_kept] and may only go down.
final _name = RegExp(r'\bDecillion\b|دسیلیون');
const _kept = <String, int>{
  // Lookup keys / text wrapped by Brand.say where it is shown.
  'lib/src/core/l10n/more_fa.dart': 9,
  'lib/src/core/l10n/static_labels.dart': 2,
  'lib/src/data/local_messenger/engine.dart': 4,
  'lib/src/features/admin/presentation/admin_sections.dart': 1,
  'lib/src/features/conversation/presentation/widgets/room_chat/people.dart': 1,
  'lib/src/features/messengers/presentation/ai_messengers.dart': 4,
  'lib/src/features/messengers/presentation/login/login_tutorials.dart': 8,
  'lib/src/features/tools/presentation/elpian_app/elpian_app_host.dart': 1,
  'lib/src/shared/links/marketing_links.dart': 1,
  // The `Decillion` object that panels and plugins script against (an API name, not display text).
  'lib/src/shared/theme_slots/theme_elpian_sdk.dart': 4,
  'lib/src/data/local_messenger/runtime_source.dart': 1,
  // Wire names and a link to the project's own files, not display text.
  'lib/src/core/network/signing.dart': 3,
  'lib/src/features/developer/presentation/developer_workflows.dart': 3,
};

void main() {
  test('no new text in code names the platform', () {
    final found = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll('\\', '/');
      if (!path.endsWith('.dart') || path.startsWith('lib/l10n/') || path.endsWith('/brand.dart')) continue;
      var n = 0;
      for (final line in f.readAsLinesSync()) {
        final t = line.trimLeft();
        if (t.startsWith('//')) continue;
        if (_name.hasMatch(line)) n++;
      }
      if (n > 0) found[path] = n;
    }
    final grown = {
      for (final e in found.entries)
        if (e.value > (_kept[e.key] ?? 0)) e.key: '${e.value} > ${_kept[e.key] ?? 0}',
    };
    expect(grown, isEmpty, reason: 'Use Brand.name / Brand.shown / Brand.say, or an {brand} placeholder in the .arb files.');
  });

  test('the .arb texts take the name as {brand}', () {
    for (final file in ['lib/l10n/app_en.arb', 'lib/l10n/app_fa.arb']) {
      final map = jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
      final bad = [
        for (final e in map.entries)
          if (!e.key.startsWith('@') && e.value is String && _name.hasMatch(e.value as String)) e.key,
      ];
      expect(bad, isEmpty, reason: '$file spells the platform name');
    }
  });
}
