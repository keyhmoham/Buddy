import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// What lies behind a whole page.
enum Backdrop { plain, glow }

/// The ring round the picture of a person or an agent.
enum AvatarRing { none, line, colours }

/// What stands behind the letter of an avatar without a picture.
enum AvatarFill { gradient, flat, accent }

/// What surfaces are made of: solid or glass, flat or with a shadow.
abstract final class SurfaceProps {
  static const cardOpacity = NumberProp(
    'surface.card_opacity',
    group: PropGroup.surface,
    rule: Standards.surfaceOpacity,
    standard: 1,
    en: 'How solid cards are',
    fa: 'توپری کارت‌ها',
  );
  static const overlayOpacity = NumberProp(
    'surface.overlay_opacity',
    group: PropGroup.surface,
    rule: Standards.surfaceOpacity,
    standard: 1,
    en: 'How solid sheets and panels are',
    fa: 'توپری برگه‌ها و پنل‌ها',
  );
  static const barOpacity = NumberProp(
    'surface.bar_opacity',
    group: PropGroup.surface,
    rule: Standards.surfaceOpacity,
    standard: 1,
    en: 'How solid floating bars are',
    fa: 'توپری نوارهای شناور',
  );
  static const blur = NumberProp(
    'surface.blur',
    group: PropGroup.surface,
    rule: Standards.blur,
    standard: 0,
    en: 'Blur behind glass',
    fa: 'محوی پشت شیشه',
  );
  static const sheen = NumberProp(
    'surface.sheen',
    group: PropGroup.surface,
    rule: Standards.texture,
    standard: 0,
    en: 'Light on the edge of glass',
    fa: 'درخشش لبه‌ی شیشه',
  );

  static final backdrop = ChoiceProp<Backdrop>(
    'surface.backdrop',
    group: PropGroup.surface,
    values: Backdrop.values,
    standard: Backdrop.plain,
    why: 'Behind text there is one quiet tone, or a glow at the edge of it.',
    source: StandardSource.wcagContrast,
    en: 'Behind a page',
    fa: 'پشت صفحه',
    names: const {Backdrop.plain: ('One colour', 'یک رنگ'), Backdrop.glow: ('Glow of the accent', 'نور رنگ اصلی')},
  );
  static final avatarFill = ChoiceProp<AvatarFill>(
    'surface.avatar_fill',
    group: PropGroup.surface,
    values: AvatarFill.values,
    standard: AvatarFill.gradient,
    why: 'The letter keeps 3 to 1 against each of them.',
    source: StandardSource.wcagShapes,
    en: 'Avatars without a picture',
    fa: 'آواتار بدون عکس',
    names: const {
      AvatarFill.gradient: ('Colours of the person', 'رنگ‌های هر شخص'),
      AvatarFill.flat: ('One colour for each', 'یک رنگ برای هر شخص'),
      AvatarFill.accent: ('The accent for all', 'رنگ اصلی برای همه'),
    },
  );
  static final avatarRing = ChoiceProp<AvatarRing>(
    'surface.avatar_ring',
    group: PropGroup.surface,
    values: AvatarRing.values,
    standard: AvatarRing.none,
    why: 'A ring marks who it is; it never replaces the picture.',
    source: StandardSource.wcagShapes,
    en: 'Ring of avatars',
    fa: 'حلقه‌ی آواتار',
    names: const {
      AvatarRing.none: ('None', 'بدون حلقه'),
      AvatarRing.line: ('A line', 'یک خط'),
      AvatarRing.colours: ('In the colours of the person', 'با رنگ هر شخص'),
    },
  );

  static const light = NumberProp(
    'surface.light',
    group: PropGroup.surface,
    rule: Standards.tint,
    standard: 1,
    en: 'Light on the main button and card',
    fa: 'نور دکمه و کارت اصلی',
  );
  static const cardShadow = NumberProp(
    'surface.shadow_card',
    group: PropGroup.surface,
    rule: Standards.tint,
    standard: 0,
    en: 'Shadow of cards',
    fa: 'سایه‌ی کارت‌ها',
  );
  static const buttonShadow = NumberProp(
    'surface.shadow_button',
    group: PropGroup.surface,
    rule: Standards.tint,
    standard: 0,
    en: 'Shadow of buttons',
    fa: 'سایه‌ی دکمه‌ها',
  );
  static const floatShadow = NumberProp(
    'surface.shadow_float',
    group: PropGroup.surface,
    rule: Standards.tint,
    standard: .1,
    dark: .28,
    en: 'Shadow of what floats',
    fa: 'سایه‌ی شناورها',
  );
  static const barShadow = NumberProp(
    'surface.shadow_bar',
    group: PropGroup.surface,
    rule: Standards.tint,
    standard: .08,
    dark: 0,
    en: 'Shadow of the bars of a chat',
    fa: 'سایه‌ی نوارهای گفتگو',
  );
  static const shadowBlur = NumberProp(
    'surface.shadow_blur',
    group: PropGroup.surface,
    rule: Standards.shadowBlur,
    standard: 16,
    en: 'Softness of shadows',
    fa: 'نرمی سایه',
  );
  static const shadowX = NumberProp(
    'surface.shadow_x',
    group: PropGroup.surface,
    rule: Standards.shadowOffset,
    standard: 0,
    en: 'Shadow to the side',
    fa: 'سایه به کنار',
  );
  static const shadowY = NumberProp(
    'surface.shadow_y',
    group: PropGroup.surface,
    rule: Standards.shadowOffset,
    standard: 6,
    en: 'Shadow downwards',
    fa: 'سایه به پایین',
  );
  static const shadowColor = ColorProp(
    'surface.shadow_color',
    group: PropGroup.surface,
    rule: Standards.signal,
    en: 'Colour of shadows',
    fa: 'رنگ سایه',
  );

  static final all = <Prop<Object?>>[
    cardOpacity, overlayOpacity, barOpacity, blur, sheen, backdrop, avatarFill, avatarRing, //
    light, cardShadow, buttonShadow, floatShadow, barShadow, shadowBlur, shadowX,
    shadowY, shadowColor,
  ];
}
