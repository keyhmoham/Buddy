import 'package:flutter/material.dart';

import '../../../domain/models/messenger.dart';

/// The four AI assistants people ask for by name next to their messengers: Grok Bot,
/// ChatGPT Dots, Claude Duet and Muse.
///
/// None of them is a network of its own on the node. Each one is reached through a network
/// the node (or this device) already speaks, and this table says which, in the app's own
/// words, so the person is told the route, the limits and the risks before connecting:
///
/// | assistant   | route                    | the chat is                            |
/// |-------------|--------------------------|----------------------------------------|
/// | Grok Bot    | Slack                    | the bot's direct chat in the workspace |
/// | ChatGPT Dots| Slack                    | the bot's direct chat in the workspace |
/// | Muse        | WhatsApp (linked device) | the Muse chat in WhatsApp              |
/// | Claude Duet | claude.ai sign-in        | your claude.ai conversations           |
///
/// Nothing here talks to a network. It only decides how the four are presented and which of
/// the person's chats belong to which.
enum AiAssistant { grok, dots, duet, muse }

/// One assistant's presentation and route.
class AiMessenger {
  const AiMessenger({
    required this.id,
    required this.assistant,
    required this.name,
    required this.color,
    required this.short,
    required this.route,
    required this.titleHints,
    required this.en,
    required this.fa,
    this.anyChatOfRoute = false,
  });

  /// The badge id (also in `PlatformTraits`), so a [PlatformBadge] draws it.
  final String id;
  final AiAssistant assistant;
  final String name;
  final Color color;
  final String short;

  /// The network id this assistant is reached through (`slack`, `whatsapp` or `claudeai`).
  final String route;

  /// Lower-case words a chat's title carries when it is this assistant's.
  final List<String> titleHints;

  /// Every chat of [route] is this assistant's (Claude: all of the person's conversations).
  final bool anyChatOfRoute;

  final AiWords en;
  final AiWords fa;

  AiWords words(String languageCode) => languageCode == 'fa' ? fa : en;

  /// Whether [chat] belongs to this assistant.
  bool owns(BridgedChat chat) {
    if (chat.platform != route) return false;
    if (anyChatOfRoute) return true;
    // Slack and WhatsApp have many chats: only a direct chat whose title names the assistant.
    if (chat.kind != 'dm') return false;
    final title = chat.title.toLowerCase();
    return titleHints.any(title.contains);
  }

  /// The chats of this assistant, most recent first.
  List<BridgedChat> chatsIn(Iterable<BridgedChat> all) {
    final mine = [
      for (final c in all)
        if (owns(c)) c,
    ];
    mine.sort((a, b) => b.activityAt.compareTo(a.activityAt));
    return mine;
  }
}

/// What the person reads, in one language.
class AiWords {
  const AiWords({
    required this.tagline,
    required this.routeName,
    required this.steps,
    required this.limits,
    required this.openLabel,
  });

  /// One line under the name in the list.
  final String tagline;

  /// "Through Slack", "Through WhatsApp", "Through your claude.ai sign-in".
  final String routeName;

  /// How it is connected, in order.
  final List<String> steps;

  /// What it cannot do and what it risks.
  final List<String> limits;

  /// The button that opens the chat once there is one.
  final String openLabel;
}

/// The words the sheet and the list share, in both languages.
class AiCopy {
  const AiCopy({
    required this.sectionCaption,
    required this.sectionFooter,
    required this.howItConnects,
    required this.limitsAndRisks,
    required this.connected,
    required this.notConnected,
    required this.unavailable,
    required this.noChatYet,
    required this.connectVia,
    required this.connectOnDevice,
    required this.alsoOnDevice,
    required this.startChat,
    required this.notOnThisServer,
  });

  final String sectionCaption;
  final String sectionFooter;
  final String howItConnects;
  final String limitsAndRisks;
  final String connected;
  final String notConnected;
  final String unavailable;
  final String noChatYet;
  final String Function(String route) connectVia;
  final String Function(String route) connectOnDevice;
  final String alsoOnDevice;
  final String Function(String name) startChat;
  final String Function(String route) notOnThisServer;

  static AiCopy of(String languageCode) => languageCode == 'fa' ? _fa : _en;

  static final _en = AiCopy(
    sectionCaption: 'AI assistants',
    sectionFooter:
        'These assistants have no sign-in of their own. Each is reached through a messenger you already use, and its chat shows up here and in your Chats.',
    howItConnects: 'How it connects',
    limitsAndRisks: 'Limits and risks',
    connected: 'Connected',
    notConnected: 'Not connected',
    unavailable: 'Not available on this server',
    noChatYet:
        'Connected, but its chat has not appeared yet. Open it once in the messenger and it will show here.',
    connectVia: (route) => 'Connect $route',
    connectOnDevice: (route) => 'Connect $route on this device',
    alsoOnDevice: 'Or keep the login on this device only',
    startChat: (name) => 'Start a chat with $name',
    notOnThisServer: (route) => '$route is not turned on for this server.',
  );

  static final _fa = AiCopy(
    sectionCaption: 'دستیارهای هوش مصنوعی',
    sectionFooter:
        'این دستیارها ورود جداگانه‌ای ندارند. هر کدام از راه پیام‌رسانی که از قبل استفاده می‌کنید در دسترس است و گفتگویش اینجا و در گفتگوهای شما می‌آید.',
    howItConnects: 'چگونه وصل می‌شود',
    limitsAndRisks: 'محدودیت‌ها و خطرها',
    connected: 'متصل',
    notConnected: 'وصل نیست',
    unavailable: 'روی این سرور موجود نیست',
    noChatYet:
        'متصل است، اما گفتگوی آن هنوز نیامده. یک بار آن را در پیام‌رسان باز کنید تا اینجا نشان داده شود.',
    connectVia: (route) => 'اتصال $route',
    connectOnDevice: (route) => 'اتصال $route روی همین دستگاه',
    alsoOnDevice: 'یا ورود را فقط روی همین دستگاه نگه دارید',
    startChat: (name) => 'شروع گفتگو با $name',
    notOnThisServer: (route) => '$route برای این سرور روشن نیست.',
  );
}

const _slackLimits = [
  'It is not an official integration: it works through a Slack plugin, and Slack or the assistant\'s maker can change things without notice.',
  'Your Slack workspace admins can see these messages, and so does the assistant\'s company. Do not send what you would not send there.',
  'Replies come as plain text (Slack\'s buttons and cards are flattened), and the assistant\'s own app features are not here.',
  'On this device, nothing arrives while the app is closed.',
];

const _slackLimitsFa = [
  'این یک یکپارچه‌سازی رسمی نیست: از راه یک افزونه اسلک کار می‌کند و اسلک یا سازنده‌ی دستیار می‌توانند بدون خبر آن را تغییر دهند.',
  'مدیران فضای کاری اسلک شما و شرکت سازنده‌ی دستیار این پیام‌ها را می‌بینند. چیزی نفرستید که آنجا نمی‌فرستید.',
  'پاسخ‌ها به صورت متن ساده می‌آیند (دکمه‌ها و کارت‌های اسلک تخت می‌شوند) و امکانات خود برنامه‌ی دستیار اینجا نیست.',
  'روی همین دستگاه، وقتی برنامه بسته است چیزی نمی‌رسد.',
];

/// The four, in the order they are listed.
const aiMessengers = <AiMessenger>[
  AiMessenger(
    id: 'grokbot',
    assistant: AiAssistant.grok,
    name: 'Grok Bot',
    color: Color(0xFF16181C),
    short: 'GK',
    route: 'slack',
    titleHints: ['grok'],
    en: AiWords(
      tagline: 'xAI\'s Grok, as a chat, through Slack',
      routeName: 'Through Slack',
      steps: [
        'Connect your Slack account (an email link, a browser token or your Slack app tokens).',
        'In Slack, add the Grok app to your workspace and send it a first message. A workspace admin may need to allow it.',
        'Its direct chat appears here and in your Chats. Open it and write as you would to a person.',
      ],
      limits: _slackLimits,
      openLabel: 'Open Grok Bot',
    ),
    fa: AiWords(
      tagline: 'گراک xAI به شکل گفتگو، از راه اسلک',
      routeName: 'از راه اسلک',
      steps: [
        'حساب اسلک خود را وصل کنید (پیوند ایمیلی، توکن مرورگر یا توکن‌های برنامه‌ی اسلک).',
        'در اسلک برنامه‌ی Grok را به فضای کاری اضافه کنید و اولین پیام را بفرستید. شاید مدیر فضای کاری باید اجازه بدهد.',
        'گفتگوی مستقیم آن اینجا و در گفتگوهای شما می‌آید. بازش کنید و مثل یک آدم بنویسید.',
      ],
      limits: _slackLimitsFa,
      openLabel: 'باز کردن Grok Bot',
    ),
  ),
  AiMessenger(
    id: 'dots',
    assistant: AiAssistant.dots,
    name: 'ChatGPT Dots',
    color: Color(0xFF10A37F),
    short: 'DT',
    route: 'slack',
    titleHints: ['dots', 'chatgpt'],
    en: AiWords(
      tagline: 'OpenAI\'s Dots, as a chat, through Slack',
      routeName: 'Through Slack',
      steps: [
        'Connect your Slack account (an email link, a browser token or your Slack app tokens).',
        'In Slack, add the Dots (ChatGPT) app to your workspace and send it a first message.',
        'Its direct chat appears here and in your Chats. Open it and write as you would to a person.',
      ],
      limits: _slackLimits,
      openLabel: 'Open ChatGPT Dots',
    ),
    fa: AiWords(
      tagline: 'Dots از OpenAI به شکل گفتگو، از راه اسلک',
      routeName: 'از راه اسلک',
      steps: [
        'حساب اسلک خود را وصل کنید (پیوند ایمیلی، توکن مرورگر یا توکن‌های برنامه‌ی اسلک).',
        'در اسلک برنامه‌ی Dots (ChatGPT) را به فضای کاری اضافه کنید و اولین پیام را بفرستید.',
        'گفتگوی مستقیم آن اینجا و در گفتگوهای شما می‌آید. بازش کنید و مثل یک آدم بنویسید.',
      ],
      limits: _slackLimitsFa,
      openLabel: 'باز کردن ChatGPT Dots',
    ),
  ),
  AiMessenger(
    id: 'duet',
    assistant: AiAssistant.duet,
    name: 'Claude Duet',
    color: Color(0xFFD97757),
    short: 'DU',
    route: 'claudeai',
    titleHints: [],
    anyChatOfRoute: true,
    en: AiWords(
      tagline: 'Your Claude conversations, through your claude.ai sign-in',
      routeName: 'Through your claude.ai sign-in',
      steps: [
        'Sign in to claude.ai on its own page, in the window that opens. Decillion never sees your password.',
        'Your Decillion node then keeps a signed-in browser for you, because claude.ai only answers real browsers.',
        'Your conversations appear as chats here. "New conversation" starts a new one.',
      ],
      limits: [
        'Unofficial and not yet checked against a live account: Anthropic\'s terms may not allow automating a consumer account this way, and the account could be limited.',
        'This reaches your Claude conversations only. Duet\'s own agent features are not available through it.',
        'Your session is kept on the node until you disconnect, so the node can make requests as you. Only use it on a node you trust.',
        'Plain text only: no files, edits or reactions.',
      ],
      openLabel: 'Open Claude',
    ),
    fa: AiWords(
      tagline: 'گفتگوهای Claude شما، از راه ورود به claude.ai',
      routeName: 'از راه ورود به claude.ai',
      steps: [
        'در پنجره‌ای که باز می‌شود، در صفحه‌ی خود claude.ai وارد شوید. دسیلیون هرگز گذرواژه‌ی شما را نمی‌بیند.',
        'سپس نود دسیلیون شما یک مرورگر واردشده برایتان نگه می‌دارد، چون claude.ai فقط به مرورگر واقعی پاسخ می‌دهد.',
        'گفتگوهای شما اینجا به شکل چت می‌آیند. «گفتگوی تازه» یک گفتگوی نو شروع می‌کند.',
      ],
      limits: [
        'غیررسمی و هنوز روی حساب واقعی آزموده نشده: شرایط Anthropic شاید خودکارسازی حساب شخصی را اجازه ندهد و حساب ممکن است محدود شود.',
        'فقط به گفتگوهای Claude شما می‌رسد. امکانات عامل Duet از این راه در دسترس نیست.',
        'نشست شما تا زمان قطع اتصال روی نود می‌ماند و نود می‌تواند به نام شما درخواست بفرستد. فقط روی نودی که به آن اعتماد دارید.',
        'فقط متن ساده: بدون فایل، ویرایش یا واکنش.',
      ],
      openLabel: 'باز کردن Claude',
    ),
  ),
  AiMessenger(
    id: 'muse',
    assistant: AiAssistant.muse,
    name: 'Muse',
    color: Color(0xFF7C3AED),
    short: 'MU',
    route: 'whatsapp',
    titleHints: ['muse'],
    en: AiWords(
      tagline: 'Muse is a WhatsApp chat, linked through WhatsApp',
      routeName: 'Through WhatsApp',
      steps: [
        'Link this app to your WhatsApp as a device: scan the QR code in WhatsApp (Settings → Linked devices), or enter a pairing code.',
        'Message Muse once in WhatsApp if you have not yet, so its chat exists.',
        'The Muse chat appears here and in your Chats like any other WhatsApp chat.',
      ],
      limits: [
        'Muse has no API. This is your own WhatsApp chat with it, read through a linked device.',
        'WhatsApp does not welcome unofficial clients. Linking carries a small risk that the account is limited.',
        'The same link also brings in your other WhatsApp chats.',
        'On this device, nothing arrives while the app is closed.',
      ],
      openLabel: 'Open Muse',
    ),
    fa: AiWords(
      tagline: 'Muse یک گفتگوی واتس‌اپ است، از راه واتس‌اپ',
      routeName: 'از راه واتس‌اپ',
      steps: [
        'این برنامه را به‌عنوان یک دستگاه به واتس‌اپ پیوند دهید: کد QR را در واتس‌اپ (تنظیمات ← دستگاه‌های پیوندشده) اسکن کنید یا کد جفت‌سازی بزنید.',
        'اگر هنوز نکرده‌اید، یک بار در واتس‌اپ به Muse پیام بدهید تا گفتگویش ساخته شود.',
        'گفتگوی Muse مثل هر گفتگوی واتس‌اپ دیگر اینجا و در گفتگوهای شما می‌آید.',
      ],
      limits: [
        'Muse رابط برنامه‌نویسی ندارد. این گفتگوی خود شما با آن در واتس‌اپ است که از راه دستگاه پیوندشده خوانده می‌شود.',
        'واتس‌اپ برنامه‌های غیررسمی را نمی‌پسندد. پیوند دادن کمی خطر محدود شدن حساب دارد.',
        'همین پیوند گفتگوهای دیگر واتس‌اپ شما را هم می‌آورد.',
        'روی همین دستگاه، وقتی برنامه بسته است چیزی نمی‌رسد.',
      ],
      openLabel: 'باز کردن Muse',
    ),
  ),
];

AiMessenger? aiMessengerById(String id) {
  for (final a in aiMessengers) {
    if (a.id == id) return a;
  }
  return null;
}
