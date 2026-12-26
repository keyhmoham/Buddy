import '../../../core/l10n/l10n.dart';
import '../../../design/customization/props/props.dart';

/// What can be tapped in the picture of the app, and the props that make it
/// look the way it does.
enum StudioPart {
  page('Page', 'صفحه'),
  title('Titles', 'عنوان‌ها'),
  field('Search and fields', 'جستجو و فیلدها'),
  tabs('Tabs', 'زبانه‌ها'),
  card('Cards', 'کارت‌ها'),
  row('Rows', 'سطرها'),
  avatar('Avatars', 'آواتارها'),
  button('Main button', 'دکمه‌ی اصلی'),
  quietButton('Second button', 'دکمه‌ی دوم'),
  toggle('Switches', 'کلیدها'),
  fab('Floating button', 'دکمه‌ی شناور'),
  navigation('Navigation', 'ناوبری'),
  chatBar('Top of a chat', 'بالای گفتگو'),
  wall('Behind messages', 'پشت پیام‌ها'),
  theirs('Messages of others', 'پیام دیگران'),
  mine('Your messages', 'پیام شما');

  const StudioPart(this._en, this._fa);
  final String _en, _fa;
  String get label => inLanguage(_en, _fa);

  List<Prop<Object?>> get props => switch (this) {
    page => [
      ColorProps.page,
      SurfaceProps.backdrop,
      SpaceProps.page,
      LayoutProps.titles,
    ],
    title => [
      TextProps.font,
      TextProps.title,
      TextProps.titleWeight,
      TextProps.titleSpacing,
      ColorProps.ink,
    ],
    field => [
      ControlProps.field,
      ColorProps.field,
      ShapeProps.field,
      ShapeProps.fieldLine,
      SizeProps.field,
    ],
    tabs => [
      ControlProps.tabs,
      ShapeProps.tabs,
      SizeProps.tabs,
      TextProps.mediumWeight,
      ColorProps.tabInk,
    ],
    card => [
      ColorProps.card,
      ShapeProps.inner,
      ShapeProps.cardLine,
      SurfaceProps.cardShadow,
      SurfaceProps.cardOpacity,
      LayoutProps.list,
      LayoutProps.dividers,
    ],
    row => [
      SizeProps.row,
      SpaceProps.row,
      SpaceProps.rowGap,
      TextProps.body,
      TextProps.strongWeight,
      TextProps.label,
      ColorProps.secondary,
      ColorProps.unread,
    ],
    avatar => [
      SurfaceProps.avatarFill,
      ShapeProps.avatar,
      SizeProps.avatar,
      SurfaceProps.avatarRing,
    ],
    button => [
      ControlProps.button,
      ShapeProps.button,
      SizeProps.button,
      SpaceProps.button,
      SurfaceProps.buttonShadow,
      ColorProps.unread,
    ],
    quietButton => [
      ControlProps.quietButton,
      ShapeProps.buttonLine,
      ColorProps.soft,
      ColorProps.onSoft,
    ],
    toggle => [ColorProps.accent, ColorProps.switchOff, ControlProps.disabled],
    fab => [
      ControlProps.fab,
      ShapeProps.fabSmall,
      ShapeProps.fab,
      SurfaceProps.floatShadow,
      LayoutProps.fab,
    ],
    navigation => [
      LayoutProps.navigation,
      LayoutProps.navigationNames,
      LayoutProps.homeTabs,
      SizeProps.navigation,
      ColorProps.navigation,
    ],
    chatBar => [
      ChatProps.bar,
      ShapeProps.bar,
      SurfaceProps.barOpacity,
      SurfaceProps.blur,
      SurfaceProps.barShadow,
    ],
    wall => [
      ChatProps.wall,
      ColorProps.wall,
      ColorProps.wallNear,
      ColorProps.wallFar,
    ],
    theirs => [ColorProps.bubbleIn, ColorProps.onBubbleIn, ..._message],
    mine => [ColorProps.bubbleOut, ColorProps.onBubbleOut, ..._message],
  };

  static final _message = <Prop<Object?>>[
    ShapeProps.bubble,
    ShapeProps.bubbleNear,
    ChatProps.tail,
    ChatProps.gap,
    ChatProps.messageWidth,
  ];
}
