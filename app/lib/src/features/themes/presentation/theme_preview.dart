import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/props/chat_props.dart';
import '../../../design/customization/props/text_props.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/theme/app_theme.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_fab.dart';
import '../../../design/widgets/chat_parts.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/soft_search_field.dart';

/// A small page and a small chat in the look of [pack], built from the same
/// parts as the pages of the app.
class ThemePreview extends StatelessWidget {
  const ThemePreview({
    super.key,
    required this.pack,
    required this.brightness,
    this.window = WindowKind.phone,
  });
  final ThemePack pack;
  final Brightness brightness;
  final WindowKind window;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.fromPack(pack, brightness, window: window),
    child: Builder(
      builder: (context) => Material(
        color: context.palette.page,
        shape: context.style.shape(
          20,
          side: BorderSide(color: context.palette.outline),
        ),
        clipBehavior: Clip.antiAlias,
        // Nothing in here does anything: it is a picture of the design.
        child: ExcludeFocus(
          child: IgnorePointer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_page(context), _chat(context)],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _page(BuildContext context) {
    final names = [
      inLanguage('Sara', 'سارا'),
      inLanguage('Design team', 'تیم طراحی'),
    ];
    return Padding(
      padding: context.insets(const EdgeInsets.all(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.space(12),
        children: [
          Text(
            context.l10n.chats,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          SoftSearchField(hintText: context.l10n.search),
          SegmentedTabBar(
            selectedIndex: 0,
            labels: [
              context.l10n.all,
              inLanguage('People', 'افراد'),
              inLanguage('Agents', 'ایجنت‌ها'),
            ],
          ),
          ListCard(
            children: [
              for (final (i, name) in names.indexed)
                AppRow(
                  leading: LetterTile(name, size: context.metrics.avatar),
                  title: name,
                  subtitle: Text(
                    inLanguage('See you at ten.', 'ساعت ده می‌بینمت.'),
                    style: AppRow.subtitleStyle(context),
                  ),
                  time: appDigits('10:2$i'),
                  count: i == 0 ? 2 : 0,
                ),
            ],
          ),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton(
                onPressed: () {},
                child: Text(inLanguage('Main', 'اصلی')),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(inLanguage('Second', 'دوم')),
              ),
              PackSwitch(value: true, onChanged: (_) {}),
              PackSwitch(value: false, onChanged: (_) {}),
              SkyFab(onPressed: () {}, icon: AppIcons.plus, mini: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chat(BuildContext context) => CustomPaint(
    painter: ChatWallPainter(context.palette),
    child: Padding(
      padding: context.insets(const EdgeInsets.all(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.space(context.style(ChatProps.gap)),
        children: [
          for (final (mine, text) in [
            (false, inLanguage('Is the new look ready?', 'ظاهر جدید آماده است؟')),
            (true, inLanguage('Yes, have a look.', 'بله، یک نگاهی بینداز.')),
          ])
            Align(
              alignment: mine
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Container(
                padding: context.insets(const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                )),
                decoration: ThemeChrome.messageBubble(context, mine: mine),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: context.text.body,
                    height: context.style(TextProps.rowLine),
                    color: mine
                        ? context.palette.onBubbleOut
                        : context.palette.onBubbleIn,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
