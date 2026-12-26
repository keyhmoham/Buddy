import 'dart:convert';
import 'dart:io';

import 'package:buddy/src/design/tokens/app_shape.dart';
import 'package:buddy/src/design/tokens/app_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules that keep every page of the app one design. They read the source,
/// so a new page that brings a size, a corner or an icon of its own fails here
/// with the line to change.
void main() {
  /// Parts that draw for others: what an app of the Store looks like is up to
  /// its maker, and a theme decides its own values.
  const foreign = [
    'lib/src/design/',
    'lib/src/elpian/',
    'lib/src/shared/agui/',
    'lib/src/shared/ui_kit/',
    'lib/src/features/tools/presentation/elpian_app/',
    'lib/src/data/services/mock_buddy_service.dart',
  ];

  final sources = {
    for (final f in Directory('lib/src').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart'))
        if (!foreign.any(f.path.startsWith)) f.path: f.readAsLinesSync(),
  };

  /// Every match of [pattern] that [wrong] turns down, as `file:line  text`.
  List<String> find(
    RegExp pattern,
    bool Function(RegExpMatch match) wrong, {
    List<String> except = const [],
  }) => [
    for (final MapEntry(key: path, value: lines) in sources.entries)
      if (!except.any(path.endsWith))
        for (final (i, line) in lines.indexed)
          if (!line.trimLeft().startsWith('//'))
            for (final m in pattern.allMatches(line))
              if (wrong(m)) '$path:${i + 1}  ${line.trim()}',
  ];

  test('text has one of the six sizes', () {
    expect(sources.length, greaterThan(300), reason: 'the source is read');
    // A picture made of letters (an emoji to compare, a balance, a letter in
    // a big circle) may be larger than any text.
    expect(
      find(
        RegExp(r'fontSize:\s*(\d+(?:\.\d+)?)\b'),
        (m) => double.parse(m[1]!) < 30,
      ),
      isEmpty,
      reason: 'use AppText.title, heading, lead, body, label or small',
    );
    expect(
      [
        AppText.title,
        AppText.heading,
        AppText.lead,
        AppText.body,
        AppText.label,
        AppText.small,
      ],
      [24, 20, 16, 15, 13, 12],
    );
  });

  test('corners are one of the few of the app', () {
    const scale = [
      AppShape.card,
      AppShape.inner,
      AppShape.control,
      AppShape.fabSmall,
      // A pill, whatever its height.
      99.0,
      999.0,
    ];
    expect(
      find(
        RegExp(
          r'(?:Radius\.circular\(|borderRadius\(context,\s*)(\d+(?:\.\d+)?)\)',
        ),
        // Under 8 it is the end of a line, a mark or the tail of a bubble.
        (m) => double.parse(m[1]!) >= 8 && !scale.contains(double.parse(m[1]!)),
        except: const [
          // Drawings, not surfaces.
          'shared/pet/pet_creator.dart',
          // The parts themselves: bubbles, tiles and what lies inside them.
          'rooms/presentation/widgets/room_chat.dart',
          'shared/widgets/design/page_parts.dart',
        ],
      ),
      isEmpty,
      reason: 'use AppShape.card, inner, control or fabSmall',
    );
  });

  test('icons come from the one set', () {
    expect(
      find(
        RegExp(r'(?<![A-Za-z])(?:Cupertino)?Icons\.(\w+)'),
        // The marks of other companies.
        (m) => !const {
          'apple',
          'android_rounded',
          'g_mobiledata_rounded',
        }.contains(m[1]),
      ),
      isEmpty,
      reason: 'use AppIcons',
    );
  });

  test('names of sections and tags are not shouted', () {
    expect(
      find(
        RegExp(r'\b(?:text|title|label)\.toUpperCase\(\)'),
        (_) => true,
        // The Kashi theme writes the kind of a post in capitals.
        except: const ['search_feed/presentation/feed_post_card.dart'],
      ),
      isEmpty,
      reason: 'use SectionTitle, or its style',
    );
    final words =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    expect(
      [
        for (final MapEntry(:key, :value) in words.entries)
          if (!key.startsWith('@') &&
              value is String &&
              // The Kashi theme's tags.
              !const {'agent3', 'room3', 'roomsTag'}.contains(key) &&
              RegExp(r'^[A-Z]{4,}( [A-Z]+)*$').hasMatch(value))
            key,
      ],
      isEmpty,
      reason: 'write it as a sentence',
    );
  });

  test('sheets open in one way', () {
    expect(
      find(
        RegExp(r'\bshowModalBottomSheet\b'),
        (_) => true,
        except: const ['shared/widgets/adaptive_sheet.dart'],
      ),
      isEmpty,
      reason: 'use showAppSheet: a sheet on a phone, a panel on a desktop',
    );
  });
}
