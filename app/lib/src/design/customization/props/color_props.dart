import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// Where the colours a theme does not name come from.
enum PaletteRecipe {
  /// The drawn palette of the app, turned to the accent's hue.
  drawn,

  /// Mixed from the accent, the page, the card and the ink of the theme.
  mixed,

  /// Tones of the accent, as Material makes them from one colour.
  tonal,
}

/// Every colour role of the app. All but the few that a theme starts from are
/// null in the app's own design: the palette recipe draws them, and a theme
/// that names one takes over exactly that one.
abstract final class ColorProps {
  static final recipe = ChoiceProp<PaletteRecipe>(
    'color.recipe',
    group: PropGroup.color,
    values: PaletteRecipe.values,
    standard: PaletteRecipe.drawn,
    why: 'Each recipe keeps its colours readable on each other.',
    source: StandardSource.wcagContrast,
    en: 'Where colours come from',
    fa: 'رنگ‌ها از کجا می‌آیند',
    names: const {
      PaletteRecipe.drawn: ('Drawn palette', 'پالت طراحی‌شده'),
      PaletteRecipe.mixed: ('Mixed from page and accent', 'ترکیب صفحه و رنگ اصلی'),
      PaletteRecipe.tonal: ('Tones of the accent', 'سایه‌های رنگ اصلی'),
    },
  );
  static const accent = ColorProp(
    'color.accent',
    rule: Standards.signal,
    en: 'Accent',
    fa: 'رنگ اصلی',
  );
  static const tint = NumberProp(
    'color.tint',
    group: PropGroup.color,
    rule: RangeRule(
      .05,
      .45,
      step: .01,
      unit: StandardUnit.percent,
      why: 'A stronger tint fights with the text on it, a weaker one is not '
          'seen.',
      source: StandardSource.wcagContrast,
    ),
    standard: .14,
    en: 'Strength of tinted areas',
    fa: 'شدت سطح‌های رنگی',
  );
  static const textContrast = NumberProp(
    'color.text_contrast',
    group: PropGroup.color,
    rule: Standards.textContrast,
    standard: 4.5,
    en: 'Contrast of text',
    fa: 'کنتراست نوشته',
  );
  static const shapeContrast = NumberProp(
    'color.shape_contrast',
    group: PropGroup.color,
    rule: Standards.shapeContrast,
    standard: 3,
    en: 'Contrast of controls',
    fa: 'کنتراست دکمه‌ها',
  );

  static const page = _Ground('page', 'Page', 'صفحه');
  static const card = _Ground('card', 'Cards and rows', 'کارت‌ها و سطرها');
  static const field = _Ground('field', 'Fields', 'فیلدها');
  static const island = _Veil('island', 'Floating bars', 'نوارهای شناور');
  static const barrier = _Veil(
    'barrier',
    'Behind an open panel',
    'پشت پنجره‌ی باز',
  );
  static const ink = _Signal('ink', 'Text', 'نوشته');
  static const secondary = _Signal(
    'ink_secondary',
    'Second line of text',
    'خط دوم نوشته',
  );
  static const muted = _Signal('ink_muted', 'Notes and times', 'زمان و یادداشت');
  static const tabInk = _Signal('ink_tab', 'Tabs not chosen', 'زبانه‌ی انتخاب‌نشده');
  static const accentText = _Signal(
    'accent_text',
    'Accent as text',
    'نوشته با رنگ اصلی',
  );
  static const icon = _Signal('icon', 'Icon buttons', 'دکمه‌های آیکنی');
  static const soft = _Ground('soft', 'Chosen and tinted', 'انتخاب‌شده و رنگی');
  static const onSoft = _Signal('on_soft', 'Text on tinted', 'نوشته روی رنگی');
  static const ask = _Ground('ask', 'Ask row', 'سطر پرسش');
  static const divider = _Veil('divider', 'Lines between rows', 'خط بین سطرها');
  static const paneLine = _Veil('pane_line', 'Lines between panes', 'خط بین ستون‌ها');
  static const outline = _Signal('outline', 'Edges', 'لبه‌ها');
  static const avatar = _Ground('avatar', 'Letter avatars', 'آواتار حرفی');
  static const onAvatar = _Signal('on_avatar', 'Letter in avatars', 'حرف آواتار');
  static const unread = _Signal('strong', 'Main buttons and badges', 'دکمه‌ی اصلی و نشان‌ها');
  static const onUnread = _Signal('on_strong', 'Text on main buttons', 'نوشته روی دکمه‌ی اصلی');
  static const track = _Ground('track', 'Tracks and rings', 'ریل‌ها و حلقه‌ها');
  static const switchOff = _Signal('switch_off', 'Switch turned off', 'کلید خاموش');
  static const success = _Signal('success', 'Done and fine', 'انجام‌شده');
  static const warning = _Signal('warning', 'Needs attention', 'نیاز به توجه');
  static const danger = _Signal('danger', 'Errors and deletion', 'خطا و حذف');
  static const secondaryAccent = _Signal('accent_second', 'Second accent', 'رنگ دوم');
  static const warningSoft = _Ground('warning_soft', 'Warning area', 'سطح هشدار');
  static const onWarningSoft = _Signal('on_warning_soft', 'Text on a warning', 'نوشته روی هشدار');
  static const bubbleIn = _Ground('bubble_in', 'Messages of others', 'پیام دیگران');
  static const bubbleOut = _Ground('bubble_out', 'Your messages', 'پیام شما');
  static const onBubbleIn = _Signal('on_bubble_in', 'Text of others', 'نوشته‌ی دیگران');
  static const onBubbleOut = _Signal('on_bubble_out', 'Your text', 'نوشته‌ی شما');
  static const grab = _Signal('grab', 'Handle of a sheet', 'دستگیره‌ی برگه');
  static const wall = _Ground('wall', 'Behind messages', 'پشت پیام‌ها');
  static const wallNear = _Veil('wall_near', 'Glow at the top', 'نور بالای گفتگو');
  static const wallFar = _Veil('wall_far', 'Glow at the bottom', 'نور پایین گفتگو');

  /// A place of the app with an accent of its own.
  static const navigation = PartProp('nav', 'Navigation', 'ناوبری');
  static const topBar = PartProp('top_bar', 'Top bar', 'نوار بالا');
  static const feed = PartProp('feed', 'Explore and posts', 'کاوش و پست‌ها');
  static const chat = PartProp('chat', 'Chats', 'گفتگوها');
  static const desk = PartProp('desk', 'Desk', 'میز');
  static const admin = PartProp('admin', 'Admin', 'مدیریت');
  static const market = PartProp('market', 'Store', 'فروشگاه');
  static const auth = PartProp('auth', 'Sign in', 'ورود');
  static const settings = PartProp('settings', 'Settings', 'تنظیمات');
  static const identity = PartProp('identity', 'Names and marks', 'نام و نشان');
  static const halo = PartProp('halo', 'Ring of avatars', 'حلقه‌ی آواتار');
  static const fab = PartProp('fab', 'Floating button', 'دکمه‌ی شناور');
  static const links = PartProp('links', 'Links', 'پیوندها');
  static const bubbles = PartProp('bubbles', 'Marks in messages', 'نشان پیام‌ها');

  static const roles = <ColorProp>[
    page, card, field, island, barrier, ink, secondary, muted, tabInk, //
    accentText, icon, soft, onSoft, ask, divider, paneLine, outline, avatar,
    onAvatar, unread, onUnread, track, switchOff, success, warning, danger,
    secondaryAccent, warningSoft, onWarningSoft, bubbleIn, bubbleOut,
    onBubbleIn, onBubbleOut, grab, wall, wallNear, wallFar,
  ];

  static const parts = <PartProp>[
    navigation, topBar, feed, chat, desk, admin, market, auth, settings, //
    identity, halo, fab, links, bubbles,
  ];

  static final all = <Prop<Object?>>[
    recipe, accent, tint, textContrast, shapeContrast, ...roles, ...parts, //
  ];
}

/// What text stands on.
class _Ground extends ColorProp {
  const _Ground(String name, String en, String fa)
    : super('color.$name', rule: Standards.ground, en: en, fa: fa);
}

/// Text, icons and marks.
class _Signal extends ColorProp {
  const _Signal(String name, String en, String fa)
    : super('color.$name', rule: Standards.signal, en: en, fa: fa);
}

/// May let through what is under it.
class _Veil extends ColorProp {
  const _Veil(String name, String en, String fa)
    : super('color.$name', rule: Standards.veil, en: en, fa: fa);
}

/// A place of the app; without a colour of its own it takes the accent.
class PartProp extends ColorProp {
  const PartProp(this.partName, String en, String fa)
    : super('color.part.$partName', rule: Standards.signal, en: en, fa: fa);

  /// What mini apps and packages call it.
  final String partName;
}
