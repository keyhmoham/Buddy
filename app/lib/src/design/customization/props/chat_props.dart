import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

enum ChatWall { glow, pattern, plain }

enum ChatBar { islands, whole }

/// How a conversation is laid out.
abstract final class ChatProps {
  static final wall = ChoiceProp<ChatWall>(
    'chat.wall',
    group: PropGroup.chat,
    values: ChatWall.values,
    standard: ChatWall.glow,
    why: 'What lies behind messages must not be louder than they are.',
    source: StandardSource.wcagContrast,
    en: 'Behind the messages',
    fa: 'پشت پیام‌ها',
    names: const {
      ChatWall.glow: ('A soft glow', 'نور ملایم'),
      ChatWall.pattern: ('A quiet pattern', 'طرح ملایم'),
      ChatWall.plain: ('One colour', 'یک رنگ'),
    },
  );
  static final bar = ChoiceProp<ChatBar>(
    'chat.bar',
    group: PropGroup.chat,
    values: ChatBar.values,
    standard: ChatBar.islands,
    why: 'Back, the name and the menu stay where they are looked for.',
    source: StandardSource.touchTarget,
    en: 'Top of a chat',
    fa: 'بالای گفتگو',
    names: const {
      ChatBar.islands: ('Separate parts', 'بخش‌های جدا'),
      ChatBar.whole: ('One bar', 'یک نوار'),
    },
  );
  static const tail = FlagProp(
    'chat.tail',
    group: PropGroup.chat,
    rule: Standards.flag,
    standard: false,
    en: 'Messages have a tail',
    fa: 'دنباله‌ی پیام',
  );
  static const nameColours = FlagProp(
    'chat.name_colours',
    group: PropGroup.chat,
    rule: Standards.flag,
    standard: false,
    en: 'Each name in its own colour',
    fa: 'هر نام با رنگ خودش',
  );
  static const messageWidth = NumberProp(
    'chat.message_width',
    group: PropGroup.chat,
    rule: Standards.messageWidth,
    standard: .744,
    en: 'Widest message',
    fa: 'پهن‌ترین پیام',
  );
  static const gap = NumberProp(
    'chat.gap',
    group: PropGroup.chat,
    rule: Standards.tightGap,
    standard: 6,
    en: 'Between two messages',
    fa: 'بین دو پیام',
  );

  static final all = <Prop<Object?>>[
    wall, bar, tail, nameColours, messageWidth, gap, //
  ];
}
