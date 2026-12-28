// GENERATED from frontend/src/features/messenger/loginTutorials.ts (keep the two in step). {name} is the network's name.
import '../../../../core/l10n/l10n.dart';

class LoginTutorial {
  const LoginTutorial(this.title, this.steps, [this.note]);
  final String title;
  final List<String> steps;
  final String? note;
}

const _tutorials = <String, LoginTutorial>{
  'telegram:phone_number': LoginTutorial('Sign in to Telegram', [
    'Pick your country in the menu and type your number without the country code.',
    'Press Continue. Telegram sends a login code to the account\'s other devices (the “Telegram” chat), or by SMS if none is signed in.',
  ], 'Use the number of the Telegram account you want to connect, not a new one.'),
  'telegram:code': LoginTutorial('Enter the Telegram code', [
    'Open Telegram on your phone or computer. The code arrives in the chat named “Telegram” (or as an SMS).',
    'Type the code here and press Continue. Never share this code with anyone else.',
  ]),
  'telegram:password': LoginTutorial('Two-step password', [
    'Your account has Two-Step Verification, so Telegram asks for the password you chose when you turned it on.',
    'Type it here and press Continue. If you forgot it, reset it in Telegram: Settings → Privacy and Security → Two-Step Verification.',
  ], 'This is not your phone\'s lock code or the login code.'),
  'telegram:qr': LoginTutorial('Scan with Telegram', [
    'Open Telegram on your phone.',
    'Go to Settings → Devices → Link Desktop Device.',
    'Point the camera at the QR code on this screen. The code refreshes by itself every few seconds.',
  ]),
  'whatsapp:qr': LoginTutorial('Scan with WhatsApp', [
    'Open WhatsApp on the phone that has your account.',
    'Android: tap ⋮ → Linked devices → Link a device. iPhone: Settings → Linked devices → Link a device.',
    'Point the camera at the QR code on this screen. If you can\'t scan it, go back and choose “link with a phone number” instead.',
  ]),
  'whatsapp:phone': LoginTutorial('Link with a phone number', [
    'Pick your country and type the number of the WhatsApp account (without the country code).',
    'Press Continue. An 8-character code appears on the next screen.',
  ], 'Use the number that is registered in WhatsApp on your phone.'),
  'whatsapp:code': LoginTutorial('Type the code into WhatsApp', [
    'Open WhatsApp on your phone → Linked devices → Link a device.',
    'Tap “Link with phone number instead” at the bottom.',
    'Type the 8-character code shown on this screen. This page continues by itself once WhatsApp accepts it.',
  ]),
  'signal:qr': LoginTutorial(
    'Scan with Signal',
    [
      'Open Signal on your phone.',
      'Android: tap your profile picture → Linked devices → +. iPhone: Settings → Linked devices → Link New Device.',
      'Scan the QR code on this screen. Signal asks you to confirm the link on the phone.',
    ],
    'Signal only shows messages from the moment of linking; older history is never copied to a linked device.',
  ),
  'gmessages:google_account': LoginTutorial('Sign in with Google', [
    'Sign in to the same Google account that Google Messages on your phone uses.',
    'Finish any 2-step check Google shows. Nothing you type here is stored by Decillion; only the session is kept.',
  ]),
  'gmessages:botguard': LoginTutorial('Security check', [
    'Google runs a short security check in the background.',
    'Wait a few seconds. If it fails, press Cancel and start again.',
  ]),
  'gmessages:qr': LoginTutorial('Pair with Google Messages', [
    'Open Google Messages on your phone.',
    'Tap your profile picture → Device pairing → QR code scanner.',
    'Scan the QR code on this screen.',
  ]),
  'gmessages:emoji': LoginTutorial('Confirm the emoji', [
    'Your phone shows a few emoji after the scan.',
    'Tap the emoji that matches the one on this screen.',
  ]),
  'discord:token': LoginTutorial(
    'Discord account token',
    [
      'Normally the app signs in by itself in a window; sign in to Discord there and nothing else is needed.',
      'If you must paste a token: open discord.com/app in a desktop browser and sign in, press F12 for the developer tools and open the Network tab.',
      'Reload, click any request to discord.com/api, and copy the value of the “authorization” request header.',
      'Paste it here and press Continue.',
    ],
    'A token is a full key to your account: never share it. Using it from third-party apps is against Discord\'s rules, so there is some risk of the account being limited.',
  ),
  'bluesky:password': LoginTutorial(
    'Bluesky app password',
    [
      'Your handle looks like you.bsky.social (or your own domain), without the @.',
      'Do not use your main password. In Bluesky open Settings → Privacy and security → App passwords → Add app password.',
      'Name it “Decillion”, leave direct-message access allowed, and copy the generated password (xxxx-xxxx-xxxx-xxxx).',
      'Paste it here and press Continue.',
    ],
    'You can revoke this app password in Bluesky at any time without changing your main password.',
  ),
  'bale:phone': LoginTutorial(
    'Connect your Bale account',
    [
      'Choose the country and type the phone number of your Bale account.',
      'Bale sends you a code. Type it on the next screen, and then your two-step password, if you set one.',
    ],
    'Bale has no official API for personal accounts, so this uses the private protocol its web app uses. Bale can change it or block accounts that use it.',
  ),
  'bale:code': LoginTutorial('Enter the Bale code', [
    'Open Bale where you are already logged in and look for the code there, or look for an SMS.',
    'Type the code here and press Continue. Never share this code with anyone else.',
  ]),
  'bale:password': LoginTutorial('Bale two-step password', [
    'Your Bale account has a second password. Type the one you chose when you turned it on, then press Continue.',
  ], 'This is not your phone\'s lock code or the login code.'),
  'bale:login': LoginTutorial(
    'Connect a Bale bot',
    [
      'Open Bale and start a chat with @botfather, then send /start and create a new bot.',
      'Copy the bot token it gives you (it looks like 123456:ABC-DEF...).',
      'Paste it here and press Continue. The chats people have with that bot will appear in Decillion.',
    ],
    'This connects the bot, not your own chats. For your own chats go back and choose Phone number. You can revoke the token in @botfather at any time.',
  ),
  'igap:phone': LoginTutorial(
    'Connect iGap',
    [
      'Choose the country and type your iGap phone number. For a number that is not Iranian, also type the two letters of its country (for example DE).',
      'iGap sends you a code by SMS. Type it on the next screen (and then your password, if you set one).',
    ],
    'This uses iGap\'s public developer protocol from 2018 and has not been tried against iGap\'s servers: it may be refused.',
  ),
  'rubika:phone': LoginTutorial(
    'Connect Rubika',
    [
      'Choose the country and type your Rubika phone number.',
      'Rubika sends a code by SMS (and asks for your password first, if you set one). Type it on the next screen.',
    ],
    'Rubika has no official API for personal accounts, so this uses the private protocol its web app uses. Rubika can change it or block accounts that use it.',
  ),
  'soroush:phone': LoginTutorial(
    'Connect your Soroush Plus account',
    [
      'Choose the country and type the phone number of your Soroush Plus account.',
      'Soroush Plus sends you a code. Type it on the next screen, and then your two-step password, if you set one.',
    ],
    'Soroush Plus has no official API for personal accounts, so this uses the private protocol its web app uses. Soroush Plus can change it or block accounts that use it.',
  ),
  'soroush:code': LoginTutorial('Enter the Soroush Plus code', [
    'Open Soroush Plus where you are already logged in and look for the code there, or look for an SMS.',
    'Type the code here and press Continue. Never share this code with anyone else.',
  ]),
  'soroush:password': LoginTutorial('Soroush Plus two-step password', [
    'Your Soroush Plus account has a second password. Type the one you chose when you turned it on, then press Continue.',
  ], 'This is not your phone\'s lock code or the login code.'),
  'soroush:login': LoginTutorial(
    'Connect a Soroush Plus bot',
    [
      'Make a bot with Soroush Plus\'s own bot maker and copy its token (it looks like 123456:ABC-DEF...).',
      'Paste it here and press Continue. The chats people have with that bot will appear in Decillion.',
    ],
    'This connects the bot, not your own chats. For your own chats go back and choose Phone number.',
  ),
  'rubika:bot': LoginTutorial('Connect a Rubika bot', [
    'In Rubika, open @BotFather, make a bot and copy its token.',
    'Paste it here and press Continue. The chats people have with that bot will appear in Decillion.',
  ], 'This uses Rubika\'s official bot API. It connects the bot, not your own Rubika chats.'),
  'divar:code': LoginTutorial(
    'Connect Divar',
    [
      'Open Divar\'s page with the button here, sign in if it asks, and allow access.',
      'At the end you are shown a code. Come back here, type it and press Continue.',
    ],
    'This shows only the chats people start on your own ads, from their next message on. Divar does not let any app read the chats you start on other people\'s ads.',
  ),
  'eitaa:phone': LoginTutorial(
    'Connect Eitaa',
    [
      'Choose the country and type your Eitaa phone number.',
      'Eitaa sends you a code (look in the Eitaa app too). Type it on the next screen, and then your password, if you set one.',
    ],
    'Eitaa has no official API for personal accounts, so this uses the private protocol its web app uses. Eitaa can change it or block accounts that use it.',
  ),
  'basalam:login': LoginTutorial('Connect Basalam', [
    'In Basalam\'s developer panel (developers.basalam.com), make an access token for your own account.',
    'Allow it to read and write chats and to read your profile (customer.chat.read, customer.chat.write, customer.profile.read).',
    'Paste it here and press Continue.',
  ], 'The token opens your Basalam chats: do not share it. You can revoke it in Basalam\'s panel.'),
  'goftino:login': LoginTutorial('Connect Goftino', [
    'In your Goftino panel, open the settings and copy the key from the API section.',
    'Type the email of the operator you answer as. Your messages are sent under that name.',
  ], 'The key opens all chats of your website, not only yours.'),
  'gap:login': LoginTutorial('Connect a Gap bot', [
    'Make a bot in Gap\'s developer center (developer.gap.im) and copy its token.',
    'Type the bot\'s username and token here. The next screen gives you an address to enter in Gap.',
  ], 'This connects the bot, not your own Gap chats.'),
  'gap:address': LoginTutorial('Tell Gap where to deliver', [
    'Copy the whole address below.',
    'Open your bot in Gap\'s developer center, paste it as the callback address and save.',
    'Come back and press Continue, then write to your bot from Gap to try it.',
  ], 'Keep this address to yourself: whoever has it can put messages into your chats here.'),
  'zulip:login': LoginTutorial('Connect Zulip', [
    'Server is your organization\'s address, for example https://yourorg.zulipchat.com.',
    'Email is the one you sign in with.',
    'For the secret, use your password, or better your API key: in Zulip open Personal settings → Account & privacy → Show/change your API key.',
  ]),
  'irc:login': LoginTutorial('Connect IRC', [
    'Server is the host and TLS port, for example irc.libera.chat:6697.',
    'Nick is the name you use on that network.',
    'Password is only needed if your nick is registered (NickServ). Leave it empty otherwise.',
    'Channels is optional: a comma-separated list such as #one, #two that are joined right away.',
  ]),
  'twitter:juicebox_pin': LoginTutorial('X Chat PIN', [
    'X encrypts chats with a 4-digit PIN that you chose when you first opened X Chat.',
    'Type that same PIN here. It is used on this device to unlock your encrypted chats.',
  ], 'If you never set a PIN, open X Chat once in the X app to create it, then come back.'),
  '*:cookies': LoginTutorial(
    'Sign in to {name}',
    [
      'A sign-in window for {name} opens. Sign in exactly as you do on the website, including any 2-step check.',
      'Wait until the window closes by itself. Decillion only keeps the session it needs; your password is not stored.',
      'If your browser can\'t open the window, use “Paste instead” and follow the steps shown there.',
    ],
    'Tip: signing out of {name} in your normal browser can end this connection. A private window avoids that.',
  ),
  'gvoice:cookies': LoginTutorial('Sign in to Google Voice', [
    'Sign in to the Google account that owns your Google Voice number.',
    'Finish any 2-step check Google shows, then wait for the window to close.',
  ]),
  '*:qr': LoginTutorial('Scan the QR code', [
    'Open the app of this network on the phone that has your account.',
    'Find “Linked devices” (or “Scan QR”) in its settings.',
    'Scan the code on this screen. It refreshes by itself.',
  ]),
};

/// The tutorial for a step of a network, or null when there is nothing to teach.
LoginTutorial? tutorialFor(String platformId, String platformName, String stepId, String stepType) {
  if (stepType == 'complete') return null;
  final last = stepId.split('.').last;
  final kind = stepType == 'cookies' ? 'cookies' : last;
  final t = _tutorials['$platformId:$last'] ?? _tutorials['$platformId:$kind'] ?? _tutorials['*:$kind'];
  if (t == null) return null;
  String fill(String s) => appL10n.data(s).replaceAll('{name}', platformName);
  return LoginTutorial(fill(t.title), [for (final s in t.steps) fill(s)], t.note == null ? null : fill(t.note!));
}
