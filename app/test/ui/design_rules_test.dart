import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/tokens/app_text.dart';

/// The rules that keep every page of the app one design. They read the source,
/// so a new page that brings a size, a corner or an icon of its own fails here
/// with the line to change.
void main() {
  /// Parts that draw for others: what an app of the Store looks like is up to
  /// its maker, charts keep their own scale, and the design itself is where
  /// the numbers are.
  const foreign = [
    'lib/src/design/standards/',
    'lib/src/design/customization/',
    'lib/src/design/tokens/',
    'lib/src/elpian/',
    'lib/src/shared/ui_kit/',
    'lib/src/domain/models/tool_templates.dart',
  ];

  /// Drawings and pages of a document: they look the same in every theme.
  const pictures = [
    // The creature is itself in every theme.
    'shared/pet/pet.dart',
    'shared/pet/pet_creator.dart',
    'files/presentation/document_views.dart',
    'desk/presentation/board/board_painter.dart',
    'desk/presentation/compact_board.dart',
    'conversation/presentation/widgets/room_chat_wallpaper.dart',
    'shared/rich_text/rich_post_chart.dart',
    'design/widgets/skeleton.dart',
    // Code, where bold is a keyword.
    'design/widgets/code_highlight.dart',
  ];

  final sources = {
    for (final f in Directory('lib/src').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart'))
        if (!foreign.any(f.path.startsWith)) f.path: f.readAsLinesSync(),
  };

  /// Every match of [pattern] that [wrong] turns down, as `file:line  text`.
  List<String> find(RegExp pattern, bool Function(RegExpMatch match) wrong, {List<String> except = const []}) => [
    for (final MapEntry(key: path, value: lines) in sources.entries)
      if (!except.any(path.endsWith))
        for (final (i, line) in lines.indexed)
          if (!line.trimLeft().startsWith('//'))
            for (final m in pattern.allMatches(line))
              if (wrong(m)) '$path:${i + 1}  ${line.trim()}',
  ];

  test('the six sizes of text are the ones of the design', () {
    expect(sources.length, greaterThan(300), reason: 'the source is read');
    expect(
      [AppText.title, AppText.heading, AppText.lead, AppText.body, AppText.label, AppText.small],
      [24, 20, 16, 15, 13, 12],
    );
  });

  // A number that is written into a page is one no theme can change and no
  // standard holds, so each kind of them has one way to be asked for.
  for (final (what, pattern, ask, wrong) in <(String, RegExp, String, bool Function(double))>[
    (
      'text',
      // A picture made of letters (a balance, a letter in a big circle) may
      // be larger than any text.
      RegExp(r'[fF]ontSize(?::|\s=)\s*(?:\w+ \? )?(\d+(?:\.\d+)?)\b'),
      'context.text.title, heading, lead, body, label or small',
      (n) => n > 0 && n < 30,
    ),
    ('weights', RegExp(r'FontWeight\.w([5-9])00'), 'context.weight(600)', (_) => true),
    (
      'corners',
      RegExp(r'Radius\.circular\((\d+(?:\.\d+)?)\)'),
      'context.corners(12)',
      // The end of a line or a pill, whatever its height.
      (n) => n >= 5 && n < 99,
    ),
    ('gaps', RegExp(r'SizedBox\((?:width|height): (\d+(?:\.\d+)?)\)'), 'context.space(8)', (n) => n < 48),
    (
      'insets',
      RegExp(r'(?:padding|margin): (?:const )?EdgeInsets\w*\.\w+\([^()]*?\b(\d+(?:\.\d+)?)\s*[,)]'),
      'context.insets(const EdgeInsets.all(8))',
      (n) => n > 0,
    ),
  ]) {
    test('$what follow the theme', () {
      expect(find(pattern, (m) => wrong(double.parse(m[1]!)), except: pictures), isEmpty, reason: 'use $ask');
    });
  }

  // A theme may cut its corners off or make them smooth. Flutter's own boxes
  // only know round ones.
  test('boxes, presses and pictures take the kind of corner of the theme', () {
    final wrong = <String>[];
    for (final MapEntry(key: path, value: lines) in sources.entries) {
      if (path.contains('/design/theme/') || path.endsWith('corner_clip.dart') || pictures.any(path.endsWith)) {
        continue;
      }
      final text = lines.join('\n');
      for (final m in RegExp(
        r'\b(BoxDecoration|ClipRRect|InkWell|InkResponse|Material|RoundedRectangleBorder)\(',
      ).allMatches(text)) {
        final own = _ownArguments(text, m.end);
        if (!own.contains('borderRadius:')) continue;
        // A line at one side only, which no other kind of box can draw, and a
        // handle that is a circle or a small square.
        if (own.contains('border: Border') || own.contains('BorderDirectional') || own.contains('shape:')) {
          continue;
        }
        final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
        wrong.add('$path:$line  ${m[1]}');
      }
    }
    expect(
      wrong,
      isEmpty,
      reason:
          'use ShapeDecoration(shape: context.style.shape(12)), CornerClip or '
          'customBorder',
    );
  });

  test('icons come from the one set', () {
    expect(
      find(
        RegExp(r'(?<![A-Za-z])(?:Cupertino)?Icons\.(\w+)'),
        // The marks of other companies.
        (m) => !const {'apple', 'g_mobiledata_rounded'}.contains(m[1]),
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
        except: const ['posts/presentation/feed_post_card.dart'],
      ),
      isEmpty,
      reason: 'use SectionTitle, or its style',
    );
    final words = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
    expect(
      [
        for (final MapEntry(:key, :value) in words.entries)
          if (!key.startsWith('@') &&
              value is String &&
              // The Kashi theme's tags.
              !const {'agent3', 'room3'}.contains(key) &&
              RegExp(r'^[A-Z]{4,}( [A-Z]+)*$').hasMatch(value))
            key,
      ],
      isEmpty,
      reason: 'write it as a sentence',
    );
  });

  // Each of these was drawn in its own way on some page, so every kind of them
  // has one part now, which every theme can change.
  for (final (names, use, except) in <(String, String, List<String>)>[
    ('AlertDialog|SimpleDialog|showDialog', 'askFirst, askText or showAppForm', []),
    (
      'ListTile|SwitchListTile|CheckboxListTile|RadioListTile|ExpansionTile|Card',
      'AppRow, QuietTile, QuietSwitchTile, AppCheckRow or ConsoleFold in a ListCard',
      [],
    ),
    ('Chip|ChoiceChip|FilterChip|ActionChip|InputChip', 'AppChip to press, AppTag to read', []),
    ('DropdownButton|DropdownButtonFormField|DropdownMenu', 'SettingsChoiceRow or AppChoiceField', []),
    ('SegmentedButton|ToggleButtons', 'SegmentedTabBar', []),
    ('TabBar', 'SegmentedTabBar', ['design/widgets/segmented_tab_bar.dart']),
    ('PopupMenuButton|showMenu', 'AppPopupMenuButton, showActions or showAppMenu', []),
    ('OutlineInputBorder|UnderlineInputBorder', 'AppTextField', ['design/theme/material_theme.dart']),
    ('DataTable|Stepper', 'ConsoleTable', []),
  ]) {
    test('no page draws its own ${names.split('|').first}', () {
      expect(
        find(RegExp('(?<![A-Za-z_.])(?:$names)(?:<[^>]*>+)?\\('), (_) => true, except: except),
        isEmpty,
        reason: 'use $use',
      );
    });
  }

  test('a list meets what stays above or below it in one way', () {
    // Only the only child of a Column may fill it and scroll. A list beside
    // something (in a Row) scrolls sideways or has nothing over it.
    final list = RegExp(
      r'\b(?:Expanded|Flexible)\(\s*(?:key:[^,]*,\s*)?child:\s*(?:[^,;]*\?\s*)?'
      r'(?:RefreshIndicator|NearEnd|\w*ListView|SingleChildScrollView|CustomScrollView|NestedScrollView|GridView|TabBarView)\b',
    );
    const alone = [
      'design/widgets/scroll_edges.dart',
      // Lines of code, which scroll sideways.
      'files/presentation/code_view.dart',
      // The whole sheet scrolls.
      'messengers/presentation/login_flow_sheet.dart',
      // The few words of a question a mini app asks.
      'messengers/presentation/mini_app/mini_app_page.dart',
    ];
    expect(
      [
        for (final MapEntry(key: path, value: lines) in sources.entries)
          if (!alone.any(path.endsWith))
            for (final m in list.allMatches(lines.join('\n')))
              '$path:${'\n'.allMatches(lines.join('\n').substring(0, m.start)).length + 1}',
      ],
      isEmpty,
      reason: 'use ScrollEdges(top: …, child: …, bottom: …), see docs/design-rules.md',
    );
  });

  test('a field has its name above it', () {
    expect(find(RegExp(r'\blabelText:'), (_) => true), isEmpty, reason: 'use AppTextField(label: …)');
  });

  test('what went wrong is said in words', () {
    expect(
      find(
        RegExp(
          r"""(?:(?:title|text|body|message|subtitle|error): |Text\(|say\(|showMessage\()'[^']*\$\{?(?:e|error|err|\w+\.error)\b(?!\[)""",
        ),
        (_) => true,
      ),
      isEmpty,
      reason: 'use errorText(e): nobody can read the name of an exception',
    );
  });

  test('the web app waits for no font from another server', () {
    // Without a family of this name the web engine fetches Roboto from
    // fonts.gstatic.com before it draws the first frame.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- family: Roboto\n'));
    for (final m in RegExp(r'- asset: (assets/fonts/Roboto\S+)').allMatches(pubspec)) {
      expect(File(m[1]!).existsSync(), isTrue, reason: m[1]);
    }
  });

  test('sheets open in one way', () {
    expect(
      find(RegExp(r'\bshowModalBottomSheet\b'), (_) => true, except: const ['design/widgets/adaptive_sheet.dart']),
      isEmpty,
      reason: 'use showAppSheet: a sheet on a phone, a panel on a desktop',
    );
  });
}

/// What is written between the bracket that ends at [start] and its other
/// half, without what stands in brackets inside it.
String _ownArguments(String text, int start) {
  final own = StringBuffer();
  var depth = 1;
  for (var i = start; i < text.length; i++) {
    final c = text[i];
    if ('([{'.contains(c)) depth++;
    if (depth == 1) own.write(c);
    if (')]}'.contains(c) && --depth == 0) break;
  }
  return own.toString();
}
