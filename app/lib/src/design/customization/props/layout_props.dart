import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../feature_slots.dart';
import '../prop.dart';

/// Which end of the page something stands at. In a page that reads from the
/// right, the start is on the right.
enum Side { start, end }

enum TitlePlace { start, center }

/// The bar of places at the bottom of a phone.
enum NavigationLook { floating, attached }

enum NavigationNames { always, chosen, never }

/// How the rows of a list are held together.
enum ListLook { joined, apart, plain }

/// Where things stand: the order of places, the side of buttons, how lists and
/// bars are put together.
abstract final class LayoutProps {
  static const homeTabs = OrderProp(
    'layout.home_tabs',
    rule: OrderRule(
      [FeatureSlots.homeChats, FeatureSlots.homeExplore, FeatureSlots.homeYou],
      min: 2,
      max: Standards.destinationsMax,
      // Without it nobody finds the settings, or the way back to a default
      // theme.
      required: [FeatureSlots.homeYou],
      open: true,
      why: 'A phone has room for two to five places, and the settings must '
          'stay within reach.',
      source: StandardSource.touchTarget,
    ),
    standard: [
      FeatureSlots.homeChats,
      FeatureSlots.homeExplore,
      FeatureSlots.homeYou,
    ],
    en: 'Places at the bottom of a phone',
    fa: 'بخش‌های پایین گوشی',
  );
  static const settingsSections = OrderProp(
    'layout.settings_sections',
    rule: OrderRule(
      FeatureSlots.settings,
      required: FeatureSlots.settings,
      open: true,
      why: 'A person must always find their account, their privacy and the way '
          'to another theme: a theme may move them, not hide them.',
      source: StandardSource.rendering,
    ),
    standard: FeatureSlots.settings,
    en: 'Parts of the settings',
    fa: 'بخش‌های تنظیمات',
  );
  static const profileEntries = OrderProp(
    'layout.profile_entries',
    rule: OrderRule(
      FeatureSlots.profile,
      required: [FeatureSlots.profileSettings, FeatureSlots.profileDevices],
      open: true,
      why: 'The settings, and the way to sign out another device, must stay '
          'within reach.',
      source: StandardSource.rendering,
    ),
    standard: FeatureSlots.profile,
    en: 'Entries of the account menu',
    fa: 'گزینه‌های منوی حساب',
  );

  static final navigation = _choice(
    'navigation',
    NavigationLook.values,
    NavigationLook.floating,
    'Navigation of a phone',
    'ناوبری گوشی',
    const {
      NavigationLook.floating: ('Floats over the page', 'شناور روی صفحه'),
      NavigationLook.attached: ('A bar at the edge', 'نوار چسبیده به لبه'),
    },
  );
  static final navigationNames = _choice(
    'navigation_names',
    NavigationNames.values,
    NavigationNames.always,
    'Names under the icons',
    'نام زیر آیکن‌ها',
    const {
      NavigationNames.always: ('Always', 'همیشه'),
      NavigationNames.chosen: ('Only the chosen one', 'فقط انتخاب‌شده'),
      NavigationNames.never: ('Never', 'هیچ‌وقت'),
    },
  );
  static final assistant = _choice(
    'assistant',
    Side.values,
    Side.end,
    'Assistant beside the navigation',
    'دستیار کنار ناوبری',
    _sides,
  );
  static final titles = _choice(
    'titles',
    TitlePlace.values,
    TitlePlace.start,
    'Titles of pages',
    'عنوان صفحه‌ها',
    const {
      TitlePlace.start: ('At the start', 'در ابتدا'),
      TitlePlace.center: ('In the middle', 'در وسط'),
    },
  );
  static final fab = _choice(
    'fab',
    Side.values,
    Side.end,
    'Floating buttons',
    'دکمه‌های شناور',
    _sides,
  );
  static final rail = _choice(
    'rail',
    Side.values,
    Side.start,
    'Navigation of a wide window',
    'ناوبری پنجره‌ی پهن',
    _sides,
  );
  static final list = _choice(
    'list',
    ListLook.values,
    ListLook.joined,
    'Rows of a list',
    'سطرهای فهرست',
    const {
      ListLook.joined: ('In one card', 'در یک کارت'),
      ListLook.apart: ('Each in its card', 'هر کدام در یک کارت'),
      ListLook.plain: ('On the page', 'روی صفحه'),
    },
  );
  static const dividers = FlagProp(
    'layout.dividers',
    group: PropGroup.layout,
    rule: Standards.flag,
    standard: true,
    en: 'Lines between rows',
    fa: 'خط بین سطرها',
  );
  static const readingWidth = NumberProp(
    'layout.reading_width',
    group: PropGroup.layout,
    rule: Standards.readingWidth,
    standard: 640,
    en: 'Widest column of a page or a chat',
    fa: 'پهن‌ترین ستون صفحه یا گفتگو',
  );
  static const listWidth = NumberProp(
    'layout.list_width',
    group: PropGroup.layout,
    rule: Standards.sidePane,
    standard: 360,
    en: 'Width of the list beside a page',
    fa: 'عرض فهرست کنار صفحه',
  );

  static final all = <Prop<Object?>>[
    homeTabs, settingsSections, profileEntries, navigation, //
    navigationNames, assistant, titles, fab, rail, list, dividers,
    readingWidth, listWidth,
  ];

  static const _sides = {
    Side.start: ('At the start', 'در ابتدا'),
    Side.end: ('At the end', 'در انتها'),
  };

  static ChoiceProp<E> _choice<E extends Enum>(
    String name,
    List<E> values,
    E standard,
    String en,
    String fa,
    Map<E, (String, String)> names,
  ) => ChoiceProp<E>(
    'layout.$name',
    group: PropGroup.layout,
    values: values,
    standard: standard,
    why: 'Each of these keeps everything within reach.',
    source: StandardSource.windowSizes,
    en: en,
    fa: fa,
    names: names,
  );
}
