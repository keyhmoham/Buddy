import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/props/props.dart';
import '../../../../design/customization/theme_pack.dart';
import '../../../../design/theme/app_theme.dart';
import '../../../../design/theme/pack_switch.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_fab.dart';
import '../../../../design/widgets/chat_parts.dart';
import '../../../../design/widgets/floating_chat_header.dart';
import '../../../../design/widgets/letter_tile.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../domain/studio_part.dart';

/// The pages of the picture.
enum StudioScene {
  chats('Chats', 'گفتگوها', AppIcons.messagesSquare),
  chat('One chat', 'یک گفتگو', AppIcons.chat),
  controls('Controls', 'دکمه‌ها', AppIcons.shapes);

  const StudioScene(this._en, this._fa, this.icon);
  final String _en, _fa;
  final IconData icon;
  String get label => inLanguage(_en, _fa);
}

/// One page of the app in the look of [pack], built from the very parts the
/// app is built of. Tapping a part opens its props.
class StudioPicture extends StatelessWidget {
  const StudioPicture({
    super.key,
    required this.pack,
    required this.brightness,
    required this.scene,
    this.window = WindowKind.phone,
    this.chosen,
    this.onPart,
  });
  final ThemePack pack;
  final Brightness brightness;
  final WindowKind window;
  final StudioScene scene;
  final StudioPart? chosen;
  final ValueChanged<StudioPart>? onPart;

  @override
  Widget build(BuildContext context) => _Parts(
    chosen: chosen,
    onPart: onPart,
    child: Theme(
      data: AppTheme.fromPack(pack, brightness, window: window),
      child: Builder(
        builder: (context) => Material(
          color: context.palette.page,
          child: switch (scene) {
            StudioScene.chats => _chats(context),
            StudioScene.chat => _chat(context),
            StudioScene.controls => _controls(context),
          },
        ),
      ),
    ),
  );

  Widget _page(BuildContext context, List<Widget> children) => _Spot(
    StudioPart.page,
    leaf: false,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.style(SpaceProps.page),
        vertical: context.space(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.space(12),
        children: children,
      ),
    ),
  );

  Widget _title(BuildContext context, String text) => _Spot(
    StudioPart.title,
    child: Text(
      text,
      textAlign: context.style(LayoutProps.titles) == TitlePlace.center
          ? TextAlign.center
          : TextAlign.start,
      style: Theme.of(context).textTheme.headlineSmall,
    ),
  );

  Widget _chats(BuildContext context) {
    final people = [
      (inLanguage('Sara', 'سارا'), inLanguage('Tap any part to change it', 'روی هر بخش بزن تا عوضش کنی'), 2),
      (
        inLanguage('Design team', 'تیم طراحی'),
        inLanguage('The new look is ready', 'ظاهر جدید آماده است'),
        0,
      ),
      (inLanguage('Omid', 'امید'), inLanguage('Thank you!', 'ممنون!'), 0),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _page(context, [
          _title(context, context.l10n.chats),
          _Spot(
            StudioPart.field,
            child: SoftSearchField(hintText: context.l10n.search),
          ),
          _Spot(
            StudioPart.tabs,
            child: SegmentedTabBar(
              selectedIndex: 0,
              labels: [
                context.l10n.all,
                inLanguage('People', 'افراد'),
                inLanguage('Agents', 'ایجنت‌ها'),
              ],
            ),
          ),
          _Spot(
            StudioPart.card,
            leaf: false,
            child: ListCard(
              children: [
                for (final (i, (name, text, unread)) in people.indexed)
                  _Spot(
                    StudioPart.row,
                    leaf: false,
                    child: AppRow(
                      leading: _Spot(
                        StudioPart.avatar,
                        child: LetterTile(name),
                      ),
                      title: name,
                      subtitle: Text(text, style: AppRow.subtitleStyle(context)),
                      time: appDigits('10:2$i'),
                      count: unread,
                    ),
                  ),
              ],
            ),
          ),
        ]),
        _Spot(
          StudioPart.navigation,
          child: Padding(
            padding: context.style(LayoutProps.navigation) ==
                    NavigationLook.attached
                ? EdgeInsets.zero
                : context.insets(const EdgeInsets.fromLTRB(24, 0, 24, 16)),
            child: Material(
              color: context.palette.island,
              shape: context.style.shape(
                context.style(LayoutProps.navigation) == NavigationLook.attached
                    ? 0
                    : context.style(ShapeProps.bar),
              ),
              clipBehavior: Clip.antiAlias,
              child: NavigationBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                destinations: [
                  for (final (icon, name) in [
                    (AppIcons.chat, context.l10n.chats),
                    (AppIcons.compass, context.l10n.explore),
                    (AppIcons.person, context.l10n.you),
                  ])
                    NavigationDestination(icon: Icon(icon), label: name),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chat(BuildContext context) => _Spot(
    StudioPart.wall,
    leaf: false,
    child: CustomPaint(
      painter: ChatWallPainter(context.palette),
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(0, 0, 0, 16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space(context.style(ChatProps.gap)),
          children: [
            _Spot(
              StudioPart.chatBar,
              child: FloatingChatPill(
                start: const _Icon(AppIcons.chevronBack),
                end: const _Icon(AppIcons.more),
                child: Row(
                  children: [
                    SizedBox(width: context.space(10)),
                    LetterTile(inLanguage('Sara', 'سارا'), size: 32),
                    SizedBox(width: context.space(10)),
                    Expanded(
                      child: Text(
                        inLanguage('Sara', 'سارا'),
                        style: AppRow.titleStyle(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: context.space(8)),
            for (final (mine, text) in [
              (false, inLanguage('Is the new look ready?', 'ظاهر جدید آماده است؟')),
              (false, inLanguage('I would love to see it.', 'خیلی دوست دارم ببینمش.')),
              (true, inLanguage('Yes, have a look.', 'بله، یک نگاهی بینداز.')),
              (
                true,
                inLanguage(
                  'It holds in light and in dark.',
                  'هم در روشن خوب است هم در تیره.',
                ),
              ),
              (false, inLanguage('Beautiful!', 'چه زیبا!')),
            ])
              Padding(
                padding: context.insets(
                  const EdgeInsets.symmetric(horizontal: ChatMetrics.side),
                ),
                child: _message(context, mine, text),
              ),
            SizedBox(height: context.space(8)),
            Padding(
              padding: context.insets(
                const EdgeInsets.symmetric(horizontal: ChatMetrics.side),
              ),
              child: _Spot(
                StudioPart.field,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: inLanguage('Message', 'پیام'),
                    prefixIcon: const Icon(AppIcons.paperclip),
                    suffixIcon: const Icon(AppIcons.mic),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _message(BuildContext context, bool mine, String text) => Align(
    alignment: mine
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: FractionallySizedBox(
      widthFactor: context.style(ChatProps.messageWidth),
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Align(
        alignment: mine
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: _Spot(
          mine ? StudioPart.mine : StudioPart.theirs,
          child: Container(
            padding: context.insets(
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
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
      ),
    ),
  );

  Widget _controls(BuildContext context) => _page(context, [
    _title(context, inLanguage('Settings', 'تنظیمات')),
    _Spot(
      StudioPart.card,
      leaf: false,
      child: ListCard(
        children: [
          for (final (icon, name, on) in [
            (AppIcons.bell, inLanguage('Notifications', 'اعلان‌ها'), true),
            (AppIcons.moon, inLanguage('Quiet hours', 'ساعت‌های آرام'), false),
          ])
            _Spot(
              StudioPart.row,
              leaf: false,
              child: AppRow(
                leading: Icon(icon, color: context.palette.secondary),
                title: name,
                end: _Spot(
                  StudioPart.toggle,
                  child: PackSwitch(value: on, onChanged: (_) {}),
                ),
              ),
            ),
        ],
      ),
    ),
    Row(
      spacing: context.space(8),
      children: [
        Expanded(
          child: _Spot(
            StudioPart.button,
            child: FilledButton(
              onPressed: () {},
              child: Text(inLanguage('Continue', 'ادامه')),
            ),
          ),
        ),
        Expanded(
          child: _Spot(
            StudioPart.quietButton,
            child: FilledButton.tonal(
              onPressed: () {},
              child: Text(inLanguage('Not now', 'بعداً')),
            ),
          ),
        ),
      ],
    ),
    _Spot(
      StudioPart.field,
      child: TextField(
        decoration: InputDecoration(
          hintText: inLanguage('Your name', 'نام شما'),
        ),
      ),
    ),
    Row(
      children: [
        for (final name in [
          inLanguage('Ali', 'علی'),
          inLanguage('Mina', 'مینا'),
          inLanguage('Reza', 'رضا'),
          inLanguage('Tara', 'تارا'),
        ])
          Padding(
            padding: context.insetsDirectional(
              const EdgeInsetsDirectional.only(end: 8),
            ),
            child: _Spot(StudioPart.avatar, child: LetterTile(name)),
          ),
        const Spacer(),
        _Spot(
          StudioPart.fab,
          child: SkyFab(onPressed: () {}, icon: AppIcons.plus, mini: true),
        ),
      ],
    ),
  ]);
}

class _Icon extends StatelessWidget {
  const _Icon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 44,
    child: Icon(icon, size: context.iconSize(20), color: context.palette.icon),
  );
}

/// Which part is open and what a tap on one does.
class _Parts extends InheritedWidget {
  const _Parts({
    required this.chosen,
    required this.onPart,
    required super.child,
  });
  final StudioPart? chosen;
  final ValueChanged<StudioPart>? onPart;

  @override
  bool updateShouldNotify(_Parts old) =>
      chosen != old.chosen || onPart != old.onPart;
}

/// A part of the picture that can be tapped; the one whose props are open has
/// a frame. A [leaf] does nothing else: it is a picture of a control.
class _Spot extends StatelessWidget {
  const _Spot(this.part, {required this.child, this.leaf = true});
  final StudioPart part;
  final Widget child;
  final bool leaf;

  @override
  Widget build(BuildContext context) {
    final parts = context.dependOnInheritedWidgetOfExactType<_Parts>()!;
    final open = parts.chosen == part;
    return Semantics(
      button: true,
      selected: open,
      label: part.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: parts.onPart == null ? null : () => parts.onPart!(part),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: context.style.shape(
              context.corner(8),
              side: open
                  ? BorderSide(color: context.palette.accent, width: 2)
                  : BorderSide.none,
            ),
          ),
          child: leaf
              ? ExcludeFocus(child: IgnorePointer(child: child))
              : child,
        ),
      ),
    );
  }
}
