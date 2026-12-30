/// Persian for fixed English words that are kept in data (the steps of a
/// sign-in, reasons of a report, names of tools) and shown through
/// [StaticLabels.data]. Texts of a page itself live in the .arb files.
const moreFa = <String, String>{
  'Sign in to Telegram': 'ورود به تلگرام',
  'Pick your country in the menu and type your number without the country code.':
      'کشورتان را از منو انتخاب کنید و شماره را بدون کد کشور بنویسید.',
  'Press Continue. Telegram sends a login code to the account\'s other devices (the “Telegram” chat), or by SMS if none is signed in.':
      '«ادامه» را بزنید. تلگرام کد ورود را به دستگاه‌های دیگر همین حساب (گفتگوی «Telegram») می‌فرستد، یا اگر جایی وارد نشده باشید با پیامک.',
  'Use the number of the Telegram account you want to connect, not a new one.':
      'شماره‌ی همان حساب تلگرامی را بنویسید که می‌خواهید وصل کنید، نه یک شماره‌ی تازه.',
  'Enter the Telegram code': 'کد تلگرام را وارد کنید',
  'Open Telegram on your phone or computer. The code arrives in the chat named “Telegram” (or as an SMS).':
      'تلگرام را در گوشی یا رایانه باز کنید. کد در گفتگویی به نام «Telegram» (یا با پیامک) می‌رسد.',
  'Type the code here and press Continue. Never share this code with anyone else.':
      'کد را اینجا بنویسید و «ادامه» را بزنید. این کد را هرگز به کسی ندهید.',
  'Two-step password': 'رمز دومرحله‌ای',
  'Your account has Two-Step Verification, so Telegram asks for the password you chose when you turned it on.':
      'حساب شما تأیید دومرحله‌ای دارد، پس تلگرام رمزی را می‌خواهد که هنگام روشن کردن آن گذاشته‌اید.',
  'Type it here and press Continue. If you forgot it, reset it in Telegram: Settings → Privacy and Security → Two-Step Verification.':
      'آن را اینجا بنویسید و «ادامه» را بزنید. اگر فراموش کرده‌اید، در تلگرام عوضش کنید: Settings ← Privacy and Security ← Two-Step Verification.',
  'This is not your phone\'s lock code or the login code.': 'این رمز، کد قفل گوشی یا کد ورود نیست.',
  'Scan with Telegram': 'اسکن با تلگرام',
  'Open Telegram on your phone.': 'تلگرام را در گوشی باز کنید.',
  'Go to Settings → Devices → Link Desktop Device.': 'به Settings ← Devices ← Link Desktop Device بروید.',
  'Point the camera at the QR code on this screen. The code refreshes by itself every few seconds.':
      'دوربین را روی کد QR این صفحه بگیرید. کد هر چند ثانیه خودش تازه می‌شود.',
  'Scan with WhatsApp': 'اسکن با واتساپ',
  'Open WhatsApp on the phone that has your account.': 'واتساپ را در گوشی‌ای که حسابتان روی آن است باز کنید.',
  'Android: tap ⋮ → Linked devices → Link a device. iPhone: Settings → Linked devices → Link a device.':
      'اندروید: ⋮ ← Linked devices ← Link a device. آیفون: Settings ← Linked devices ← Link a device.',
  'Point the camera at the QR code on this screen. If you can\'t scan it, go back and choose “link with a phone number” instead.':
      'دوربین را روی کد QR این صفحه بگیرید. اگر نمی‌توانید اسکن کنید، برگردید و اتصال با شماره‌ی تلفن را انتخاب کنید.',
  'Link with a phone number': 'اتصال با شماره‌ی تلفن',
  'Pick your country and type the number of the WhatsApp account (without the country code).':
      'کشورتان را انتخاب کنید و شماره‌ی حساب واتساپ را (بدون کد کشور) بنویسید.',
  'Press Continue. An 8-character code appears on the next screen.':
      '«ادامه» را بزنید. در صفحه‌ی بعد یک کد ۸ نویسه‌ای می‌آید.',
  'Use the number that is registered in WhatsApp on your phone.':
      'شماره‌ای را بنویسید که واتساپ گوشی با آن ثبت شده است.',
  'Type the code into WhatsApp': 'کد را در واتساپ بنویسید',
  'Open WhatsApp on your phone → Linked devices → Link a device.':
      'واتساپ گوشی را باز کنید ← Linked devices ← Link a device.',
  'Tap “Link with phone number instead” at the bottom.': 'پایین صفحه «Link with phone number instead» را بزنید.',
  'Type the 8-character code shown on this screen. This page continues by itself once WhatsApp accepts it.':
      'کد ۸ نویسه‌ای این صفحه را بنویسید. وقتی واتساپ آن را پذیرفت، این صفحه خودش ادامه می‌دهد.',
  'Scan with Signal': 'اسکن با سیگنال',
  'Open Signal on your phone.': 'سیگنال را در گوشی باز کنید.',
  'Android: tap your profile picture → Linked devices → +. iPhone: Settings → Linked devices → Link New Device.':
      'اندروید: تصویر نمایه ← Linked devices ← +. آیفون: Settings ← Linked devices ← Link New Device.',
  'Scan the QR code on this screen. Signal asks you to confirm the link on the phone.':
      'کد QR این صفحه را اسکن کنید. سیگنال می‌خواهد اتصال را در گوشی تأیید کنید.',
  'Signal only shows messages from the moment of linking; older history is never copied to a linked device.':
      'سیگنال فقط پیام‌های پس از اتصال را نشان می‌دهد؛ پیام‌های قدیمی به دستگاه تازه نمی‌آید.',
  'Sign in with Google': 'ورود با گوگل',
  'Sign in to the same Google account that Google Messages on your phone uses.':
      'با همان حساب گوگلی وارد شوید که Google Messages گوشی از آن استفاده می‌کند.',
  'Finish any 2-step check Google shows. Nothing you type here is stored by Decillion; only the session is kept.':
      'اگر گوگل تأیید دومرحله‌ای خواست، انجامش دهید. چیزی که اینجا می‌نویسید ذخیره نمی‌شود؛ فقط نشست ورود نگه داشته می‌شود.',
  'Security check': 'بررسی امنیتی',
  'Google runs a short security check in the background.': 'گوگل یک بررسی امنیتی کوتاه در پس‌زمینه انجام می‌دهد.',
  'Wait a few seconds. If it fails, press Cancel and start again.':
      'چند ثانیه صبر کنید. اگر نشد، «لغو» را بزنید و از نو شروع کنید.',
  'Pair with Google Messages': 'جفت کردن با Google Messages',
  'Open Google Messages on your phone.': 'Google Messages را در گوشی باز کنید.',
  'Tap your profile picture → Device pairing → QR code scanner.':
      'تصویر نمایه ← Device pairing ← QR code scanner را بزنید.',
  'Scan the QR code on this screen.': 'کد QR این صفحه را اسکن کنید.',
  'Confirm the emoji': 'شکلک را تأیید کنید',
  'Your phone shows a few emoji after the scan.': 'پس از اسکن، گوشی چند شکلک نشان می‌دهد.',
  'Tap the emoji that matches the one on this screen.': 'شکلکی را بزنید که با شکلک این صفحه یکی است.',
  'Discord account token': 'توکن حساب دیسکورد',
  'Normally the app signs in by itself in a window; sign in to Discord there and nothing else is needed.':
      'معمولاً برنامه خودش در یک پنجره وارد می‌شود؛ همان‌جا وارد دیسکورد شوید و کار دیگری لازم نیست.',
  'If you must paste a token: open discord.com/app in a desktop browser and sign in, press F12 for the developer tools and open the Network tab.':
      'اگر باید توکن را بچسبانید: discord.com/app را در مرورگر رایانه باز کنید و وارد شوید، F12 را بزنید و زبانه‌ی Network را باز کنید.',
  'Reload, click any request to discord.com/api, and copy the value of the “authorization” request header.':
      'صفحه را تازه کنید، یکی از درخواست‌های discord.com/api را بزنید و مقدار سرآیند «authorization» را کپی کنید.',
  'Paste it here and press Continue.': 'آن را اینجا بچسبانید و «ادامه» را بزنید.',
  'A token is a full key to your account: never share it. Using it from third-party apps is against Discord\'s rules, so there is some risk of the account being limited.':
      'توکن کلید کامل حساب شماست: آن را به کسی ندهید. استفاده از آن در برنامه‌های دیگر خلاف قوانین دیسکورد است و ممکن است حساب محدود شود.',
  'Bluesky app password': 'رمز برنامه‌ی Bluesky',
  'Your handle looks like you.bsky.social (or your own domain), without the @.':
      'شناسه‌ی شما شبیه you.bsky.social (یا دامنه‌ی خودتان) است، بدون @.',
  'Do not use your main password. In Bluesky open Settings → Privacy and security → App passwords → Add app password.':
      'رمز اصلی را وارد نکنید. در Bluesky به Settings ← Privacy and security ← App passwords ← Add app password بروید.',
  'Name it “Decillion”, leave direct-message access allowed, and copy the generated password (xxxx-xxxx-xxxx-xxxx).':
      'نامش را «Decillion» بگذارید، دسترسی به پیام‌های مستقیم را روشن بگذارید و رمز ساخته‌شده (xxxx-xxxx-xxxx-xxxx) را کپی کنید.',
  'You can revoke this app password in Bluesky at any time without changing your main password.':
      'هر وقت بخواهید می‌توانید این رمز را در Bluesky باطل کنید، بی‌آنکه رمز اصلی عوض شود.',
  'Connect a Bale bot': 'اتصال ربات بله',
  'Open Bale and start a chat with @botfather, then send /start and create a new bot.':
      'بله را باز کنید، با @botfather گفت‌وگو را شروع کنید، /start بفرستید و یک ربات تازه بسازید.',
  'Copy the bot token it gives you (it looks like 123456:ABC-DEF...).':
      'توکنی که می‌دهد را کپی کنید (شبیه 123456:ABC-DEF... است).',
  'Paste it here and press Continue. The chats people have with that bot will appear in Decillion.':
      'اینجا بچسبانید و ادامه را بزنید. گفت‌وگوهایی که مردم با آن ربات دارند در Decillion دیده می‌شود.',
  'Connect iGap': 'اتصال آی‌گپ',
  'Choose the country and type your iGap phone number. For a number that is not Iranian, also type the two letters of its country (for example DE).':
      'کشور را انتخاب کنید و شماره آی‌گپ خود را بنویسید. اگر شماره ایرانی نیست، دو حرف کشورش را هم بنویسید (مثلاً DE).',
  'iGap sends you a code by SMS. Type it on the next screen (and then your password, if you set one).':
      'آی‌گپ یک کد پیامکی می‌فرستد. آن را در صفحه بعد بنویسید (و اگر رمز گذاشته باشید، بعد از آن رمز را).',
  'This uses iGap\'s public developer protocol from 2018 and has not been tried against iGap\'s servers: it may be refused.':
      'این روش از پروتکل عمومی توسعه‌دهندگان آی‌گپ مربوط به سال ۲۰۱۸ استفاده می‌کند و روی سرورهای آی‌گپ آزمایش نشده است؛ ممکن است رد شود.',
  'Connect Rubika': 'اتصال روبیکا',
  'Choose the country and type your Rubika phone number.': 'کشور را انتخاب کنید و شماره روبیکای خود را بنویسید.',
  'Rubika sends a code by SMS (and asks for your password first, if you set one). Type it on the next screen.':
      'روبیکا یک کد پیامکی می‌فرستد (و اگر رمز گذاشته باشید اول رمز را می‌خواهد). آن را در صفحه بعد بنویسید.',
  'Rubika has no official API for personal accounts, so this uses the private protocol its web app uses. Rubika can change it or block accounts that use it.':
      'روبیکا برای حساب شخصی API رسمی ندارد، پس این روش از پروتکل خصوصی برنامه وب آن استفاده می‌کند. روبیکا می‌تواند آن را عوض کند یا حساب‌های استفاده‌کننده را مسدود کند.',
  'Connect a Soroush Plus bot': 'اتصال ربات سروش پلاس',
  'Make a bot with Soroush Plus\'s own bot maker and copy its token (it looks like 123456:ABC-DEF...).':
      'با ربات‌ساز خود سروش پلاس یک ربات بسازید و توکنش را کپی کنید (شبیه 123456:ABC-DEF... است).',
  'Connect a Rubika bot': 'اتصال ربات روبیکا',
  'In Rubika, open @BotFather, make a bot and copy its token.':
      'در روبیکا @BotFather را باز کنید، یک ربات بسازید و توکنش را کپی کنید.',
  'This uses Rubika\'s official bot API. It connects the bot, not your own Rubika chats.':
      'این روش از API رسمی ربات روبیکا استفاده می‌کند. فقط ربات وصل می‌شود، نه گفت‌وگوهای شخصی شما در روبیکا.',
  'Connect your Bale account': 'اتصال حساب بله شما',
  'Choose the country and type the phone number of your Bale account.':
      'کشور را انتخاب کنید و شماره تلفن حساب بله خود را بنویسید.',
  'Bale sends you a code. Type it on the next screen, and then your two-step password, if you set one.':
      'بله یک کد می‌فرستد. آن را در صفحه بعد بنویسید و اگر رمز دومرحله‌ای گذاشته باشید، بعد از آن رمز را.',
  'Bale has no official API for personal accounts, so this uses the private protocol its web app uses. Bale can change it or block accounts that use it.':
      'بله برای حساب شخصی API رسمی ندارد، پس این روش از پروتکل خصوصی برنامه وب آن استفاده می‌کند. بله می‌تواند آن را عوض کند یا حساب‌های استفاده‌کننده را مسدود کند.',
  'Enter the Bale code': 'کد بله را وارد کنید',
  'Open Bale where you are already logged in and look for the code there, or look for an SMS.':
      'بله را در جایی که از قبل وارد حساب شده‌اید باز کنید و کد را آنجا ببینید، یا پیامک‌ها را نگاه کنید.',
  'Bale two-step password': 'رمز دومرحله‌ای بله',
  'Your Bale account has a second password. Type the one you chose when you turned it on, then press Continue.':
      'حساب بله شما رمز دوم دارد. رمزی را که هنگام روشن کردن آن انتخاب کرده‌اید بنویسید و ادامه را بزنید.',
  'Connect your Soroush Plus account': 'اتصال حساب سروش پلاس شما',
  'Choose the country and type the phone number of your Soroush Plus account.':
      'کشور را انتخاب کنید و شماره تلفن حساب سروش پلاس خود را بنویسید.',
  'Soroush Plus sends you a code. Type it on the next screen, and then your two-step password, if you set one.':
      'سروش پلاس یک کد می‌فرستد. آن را در صفحه بعد بنویسید و اگر رمز دومرحله‌ای گذاشته باشید، بعد از آن رمز را.',
  'Soroush Plus has no official API for personal accounts, so this uses the private protocol its web app uses. Soroush Plus can change it or block accounts that use it.':
      'سروش پلاس برای حساب شخصی API رسمی ندارد، پس این روش از پروتکل خصوصی برنامه وب آن استفاده می‌کند. سروش پلاس می‌تواند آن را عوض کند یا حساب‌های استفاده‌کننده را مسدود کند.',
  'Enter the Soroush Plus code': 'کد سروش پلاس را وارد کنید',
  'Open Soroush Plus where you are already logged in and look for the code there, or look for an SMS.':
      'سروش پلاس را در جایی که از قبل وارد حساب شده‌اید باز کنید و کد را آنجا ببینید، یا پیامک‌ها را نگاه کنید.',
  'Soroush Plus two-step password': 'رمز دومرحله‌ای سروش پلاس',
  'Your Soroush Plus account has a second password. Type the one you chose when you turned it on, then press Continue.':
      'حساب سروش پلاس شما رمز دوم دارد. رمزی را که هنگام روشن کردن آن انتخاب کرده‌اید بنویسید و ادامه را بزنید.',
  'Connect Divar': 'اتصال دیوار',
  'Open Divar\'s page with the button here, sign in if it asks, and allow access.':
      'صفحه دیوار را با دکمه همین‌جا باز کنید، اگر خواست وارد شوید و اجازه دسترسی بدهید.',
  'At the end you are shown a code. Come back here, type it and press Continue.':
      'در پایان یک کد به شما نشان داده می‌شود. به اینجا برگردید، آن را بنویسید و ادامه را بزنید.',
  'This shows only the chats people start on your own ads, from their next message on. Divar does not let any app read the chats you start on other people\'s ads.':
      'فقط گفت‌وگوهایی دیده می‌شود که دیگران روی آگهی‌های خود شما شروع می‌کنند، آن هم از پیام بعدی. دیوار به هیچ برنامه‌ای اجازه خواندن گفت‌وگوهایی را که شما روی آگهی دیگران شروع کرده‌اید نمی‌دهد.',
  'This connects the bot, not your own chats. For your own chats go back and choose Phone number. You can revoke the token in @botfather at any time.':
      'این فقط ربات را وصل می‌کند، نه گفت‌وگوهای خودتان را. برای گفت‌وگوهای خودتان برگردید و شماره تلفن را انتخاب کنید. هر زمان بخواهید توکن را در @botfather باطل کنید.',
  'This connects the bot, not your own chats. For your own chats go back and choose Phone number.':
      'این فقط ربات را وصل می‌کند، نه گفت‌وگوهای خودتان را. برای گفت‌وگوهای خودتان برگردید و شماره تلفن را انتخاب کنید.',
  'Connect Eitaa': 'اتصال ایتا',
  'Choose the country and type your Eitaa phone number.': 'کشور را انتخاب کنید و شماره ایتای خود را بنویسید.',
  'Eitaa sends you a code (look in the Eitaa app too). Type it on the next screen, and then your password, if you set one.':
      'ایتا یک کد می‌فرستد (داخل خود برنامه ایتا را هم ببینید). آن را در صفحه بعد بنویسید و اگر رمز گذاشته باشید، بعد از آن رمز را.',
  'Eitaa has no official API for personal accounts, so this uses the private protocol its web app uses. Eitaa can change it or block accounts that use it.':
      'ایتا برای حساب شخصی API رسمی ندارد، پس این روش از پروتکل خصوصی برنامه وب آن استفاده می‌کند. ایتا می‌تواند آن را عوض کند یا حساب‌های استفاده‌کننده را مسدود کند.',
  'Connect Basalam': 'اتصال باسلام',
  'In Basalam\'s developer panel (developers.basalam.com), make an access token for your own account.':
      'در پنل توسعه‌دهندگان باسلام (developers.basalam.com) برای حساب خودتان یک توکن دسترسی بسازید.',
  'Allow it to read and write chats and to read your profile (customer.chat.read, customer.chat.write, customer.profile.read).':
      'به آن اجازه خواندن و نوشتن گفت‌وگو و خواندن پروفایل بدهید (customer.chat.read، customer.chat.write، customer.profile.read).',
  'The token opens your Basalam chats: do not share it. You can revoke it in Basalam\'s panel.':
      'این توکن گفت‌وگوهای باسلام شما را باز می‌کند؛ آن را به کسی ندهید. می‌توانید آن را در پنل باسلام باطل کنید.',
  'Connect Goftino': 'اتصال گفتینو',
  'In your Goftino panel, open the settings and copy the key from the API section.':
      'در پنل گفتینو تنظیمات را باز کنید و کلید را از بخش API کپی کنید.',
  'Type the email of the operator you answer as. Your messages are sent under that name.':
      'ایمیل اپراتوری را که با نام او پاسخ می‌دهید بنویسید. پیام‌های شما با همان نام فرستاده می‌شود.',
  'The key opens all chats of your website, not only yours.':
      'این کلید همه گفت‌وگوهای وب‌سایت شما را باز می‌کند، نه فقط مال شما را.',
  'Connect a Gap bot': 'اتصال ربات گپ',
  'Make a bot in Gap\'s developer center (developer.gap.im) and copy its token.':
      'در مرکز توسعه‌دهندگان گپ (developer.gap.im) یک ربات بسازید و توکنش را کپی کنید.',
  'Type the bot\'s username and token here. The next screen gives you an address to enter in Gap.':
      'نام کاربری و توکن ربات را اینجا بنویسید. صفحه بعد نشانی‌ای می‌دهد که باید در گپ وارد کنید.',
  'This connects the bot, not your own Gap chats.': 'این فقط ربات را وصل می‌کند، نه گفت‌وگوهای شخصی شما در گپ.',
  'Tell Gap where to deliver': 'به گپ بگویید پیام‌ها را کجا بفرستد',
  'Copy the whole address below.': 'نشانی پایین را کامل کپی کنید.',
  'Open your bot in Gap\'s developer center, paste it as the callback address and save.':
      'ربات خود را در مرکز توسعه‌دهندگان گپ باز کنید، آن را به‌عنوان نشانی callback بچسبانید و ذخیره کنید.',
  'Come back and press Continue, then write to your bot from Gap to try it.':
      'برگردید و ادامه را بزنید، سپس برای آزمایش از گپ به رباتتان پیام بدهید.',
  'Keep this address to yourself: whoever has it can put messages into your chats here.':
      'این نشانی را به کسی ندهید: هر کس آن را داشته باشد می‌تواند در گفت‌وگوهای شما اینجا پیام بگذارد.',
  'Connect Zulip': 'اتصال Zulip',
  'Server is your organization\'s address, for example https://yourorg.zulipchat.com.':
      'Server نشانی سازمان شماست، مانند https://yourorg.zulipchat.com.',
  'Email is the one you sign in with.': 'ایمیل همانی است که با آن وارد می‌شوید.',
  'For the secret, use your password, or better your API key: in Zulip open Personal settings → Account & privacy → Show/change your API key.':
      'برای رمز، گذرواژه یا بهتر از آن کلید API را بدهید: در Zulip به Personal settings ← Account & privacy ← Show/change your API key بروید.',
  'Connect IRC': 'اتصال IRC',
  'Server is the host and TLS port, for example irc.libera.chat:6697.':
      'Server نام میزبان و درگاه TLS است، مانند irc.libera.chat:6697.',
  'Nick is the name you use on that network.': 'Nick نامی است که در آن شبکه دارید.',
  'Password is only needed if your nick is registered (NickServ). Leave it empty otherwise.':
      'رمز فقط وقتی لازم است که نامتان ثبت شده باشد (NickServ). وگرنه خالی بگذارید.',
  'Channels is optional: a comma-separated list such as #one, #two that are joined right away.':
      'کانال‌ها اختیاری است: فهرستی با ویرگول، مانند #one, #two که همان اول عضو می‌شوید.',
  'X Chat PIN': 'پین X Chat',
  'X encrypts chats with a 4-digit PIN that you chose when you first opened X Chat.':
      'X گفتگوها را با یک پین ۴ رقمی رمز می‌کند که نخستین بار هنگام باز کردن X Chat گذاشته‌اید.',
  'Type that same PIN here. It is used on this device to unlock your encrypted chats.':
      'همان پین را اینجا بنویسید. در همین دستگاه برای باز کردن گفتگوهای رمزشده به کار می‌رود.',
  'If you never set a PIN, open X Chat once in the X app to create it, then come back.':
      'اگر پین نگذاشته‌اید، یک بار X Chat را در برنامه‌ی X باز کنید تا ساخته شود، بعد برگردید.',
  'Sign in to {name}': 'ورود به {name}',
  'A sign-in window for {name} opens. Sign in exactly as you do on the website, including any 2-step check.':
      'پنجره‌ی ورود {name} باز می‌شود. مانند وب‌سایت وارد شوید و اگر تأیید دومرحله‌ای خواست انجام دهید.',
  'Wait until the window closes by itself. Decillion only keeps the session it needs; your password is not stored.':
      'صبر کنید تا پنجره خودش بسته شود. Decillion فقط نشست لازم را نگه می‌دارد؛ رمز شما ذخیره نمی‌شود.',
  'If your browser can\'t open the window, use “Paste instead” and follow the steps shown there.':
      'اگر مرورگر پنجره را باز نمی‌کند، راه چسباندن را انتخاب کنید و مراحل آن را پیش بروید.',
  'Tip: signing out of {name} in your normal browser can end this connection. A private window avoids that.':
      'نکته: خروج از {name} در مرورگر معمولی ممکن است این اتصال را قطع کند. پنجره‌ی خصوصی این مشکل را ندارد.',
  'Sign in to Google Voice': 'ورود به Google Voice',
  'Sign in to the Google account that owns your Google Voice number.':
      'با حساب گوگلی وارد شوید که شماره‌ی Google Voice برای آن است.',
  'Finish any 2-step check Google shows, then wait for the window to close.':
      'اگر گوگل تأیید دومرحله‌ای خواست انجام دهید و صبر کنید تا پنجره بسته شود.',
  'Scan the QR code': 'کد QR را اسکن کنید',
  'Open the app of this network on the phone that has your account.':
      'برنامه‌ی این شبکه را در گوشی‌ای که حسابتان روی آن است باز کنید.',
  'Find “Linked devices” (or “Scan QR”) in its settings.':
      'در تنظیمات آن «Linked devices» (یا «Scan QR») را پیدا کنید.',
  'Scan the code on this screen. It refreshes by itself.': 'کد این صفحه را اسکن کنید. کد خودش تازه می‌شود.',
  'Open this page in a private (incognito) window and sign in.':
      'این صفحه را در پنجره‌ی خصوصی (incognito) باز کنید و وارد شوید.',
  'Open the browser\'s developer tools (F12), go to Network and reload the page. Right-click the request for the page you signed in to, then Copy → Copy as cURL (bash).':
      'ابزار توسعه‌ی مرورگر (F12) را باز کنید، به Network بروید و صفحه را تازه کنید. روی درخواست همان صفحه راست‌کلیک کنید، سپس Copy ← Copy as cURL (bash).',
  'Sign in to claude.ai in the window that opens. Unofficial: Anthropic\'s terms may not allow this, and it only reaches your Claude chats.':
      'در پنجره‌ای که باز می‌شود وارد claude.ai شوید. غیررسمی است: شاید شرایط Anthropic اجازه ندهد و فقط به گفتگوهای Claude شما می‌رسد.',
  'Through Slack.': 'از راه Slack.',
  'Through your claude.ai sign-in.': 'با ورود claude.ai شما.',
  'Through WhatsApp.': 'از راه واتساپ.',
  'This payment could not be found. Start again.': 'این پرداخت پیدا نشد. دوباره شروع کنید.',
  'Cannot reach the server. Still trying; a payment you already made is safe.':
      'سرور در دسترس نیست. همچنان تلاش می‌کنیم؛ پرداختی که کرده‌اید محفوظ است.',
  'Open the bot in Bale': 'ربات را در بله باز کنید',
  'Send the code below to the bot. It then sends you the invoice.':
      'کد زیر را برای ربات بفرستید تا صورت‌حساب را بفرستد.',
  'Pay the invoice in Bale': 'صورت‌حساب را در بله بپردازید',
  'Payment received': 'پرداخت رسید',
  'Adding your credits. This takes a moment.': 'اعتبار در حال افزوده شدن است. کمی صبر کنید.',
  'They are in your wallet now.': 'اکنون در کیف پول شماست.',
  'This payment expired': 'مهلت این پرداخت تمام شد',
  'Nothing was charged. Start again to get a new code.': 'چیزی برداشت نشد. برای گرفتن کد تازه دوباره شروع کنید.',
  'Name it and say what the agent does.': 'نام بگذارید و بگویید عامل چه کند.',
  'Shared: your agents in every project can use it':
      'هم‌رسانی شد: عامل‌های شما در همه‌ی پروژه‌ها می‌توانند از آن استفاده کنند',
  'No longer shared': 'دیگر هم‌رسانی نمی‌شود',
  'Unlinked': 'اتصال قطع شد',
  'Deleted': 'حذف شد',
  'The sign-in did not finish.': 'ورود کامل نشد.',
  'Summarise': 'خلاصه کن',
  'Draft a reply': 'پیش‌نویس جواب',
  'Find tasks': 'پیدا کردن کارها',
  'Translate': 'ترجمه',
  'Summarise this conversation briefly. Say what is being asked of me and anything still open.':
      'این گفتگو را کوتاه خلاصه کن. بگو از من چه خواسته شده و چه چیزی هنوز باز است.',
  'Draft a reply for me to send. Keep my usual tone and be brief. Give only the text of the reply.':
      'جوابی برای فرستادن بنویس. لحن همیشگی مرا نگه دار و کوتاه باش. فقط متن جواب را بده.',
  'List the tasks, dates and decisions in this conversation that I should act on.':
      'کارها، تاریخ‌ها و تصمیم‌های این گفتگو را که باید پیگیری کنم فهرست کن.',
  'Translate the messages into English and tell me the tone.': 'پیام‌ها را به فارسی ترجمه کن و لحنشان را بگو.',
  'No matches in the loaded messages': 'در پیام‌های بارشده چیزی پیدا نشد',
  'That picture is too large (5 MB at most).': 'این تصویر بزرگ است (حداکثر ۵ مگابایت).',
  'Search': 'جستجو',
  'Try again': 'دوباره',
  'Show anyway': 'به هر حال نشان بده',
  'Wake and reconnect': 'بیدار کردن و اتصال دوباره',
  'Terms of service': 'شرایط استفاده',
  'Role: ': 'نقش: ',
  'Followers': 'دنبال‌کننده‌ها',
  'Installs': 'نصب‌ها',
  'Uptime': 'زمان کارکرد',
  'Status': 'وضعیت',
  'Members': 'اعضا',
  'Replace failed': 'جایگزینی نشد',
  'Sleep failed': 'خواباندن نشد',
  'Wake failed': 'بیدار کردن نشد',
  '# Project memory\n\nDecisions, preferences and ways of working…':
      '# حافظه‌ی پروژه\n\nتصمیم‌ها، سلیقه‌ها و شیوه‌ی کار…',
  'A port is a number from 1 to 65535.': 'درگاه عددی از ۱ تا ۶۵۵۳۵ است.',
  'Messengers on this device are not running.': 'پیام‌رسان‌های این دستگاه روشن نیستند.',
  'That is not available for chats that run on this device.': 'این کار برای گفتگوهای روی این دستگاه ممکن نیست.',
  'This sign-in has ended. Start again.': 'این ورود پایان یافته است. دوباره شروع کنید.',
  'The sign-in did not give any values. Sign in again.': 'ورود چیزی برنگرداند. دوباره وارد شوید.',
  'This took too long. Start again.': 'زیاد طول کشید. دوباره شروع کنید.',
  'The connection was lost. Open Messengers and reconnect.':
      'اتصال قطع شد. پیام‌رسان‌ها را باز کنید و دوباره وصل شوید.',
  'The connection failed.': 'اتصال برقرار نشد.',
  'Tooti is free to start. Buy credits for agent work, models and compute. Granted and purchased credits appear in your wallet; projects spend from the balance of whoever pays for the work.':
      'شروع با طوطی رایگان است. برای کار عامل‌ها، مدل‌ها و پردازش اعتبار بخرید. اعتبارهای هدیه و خریده‌شده در کیف پول شماست و پروژه‌ها از موجودی کسی که هزینه را می‌دهد خرج می‌کنند.',
  'Create a project, add agents and apps, and work in rooms and chats. Your personal Decillion assistant has a chat of its own. Invite people, share files, and let agents handle research and routine work with your approval.':
      'پروژه بسازید، عامل و برنامه اضافه کنید و در اتاق‌ها و گفتگوها کار کنید. دستیار شخصی Decillion گفتگوی خودش را دارد. دیگران را دعوت کنید، فایل بفرستید و بگذارید عامل‌ها پژوهش و کارهای روزمره را با تأیید شما انجام دهند.',
  'Agent': 'عامل',
  'Direct chat': 'گفتگوی مستقیم',
  'Person': 'شخص',
  'App': 'برنامه',
  'Workspace': 'فضای کاری',
  'Spam': 'هرزنامه',
  'Harassment or bullying': 'آزار یا زورگویی',
  'Scam or fraud': 'کلاهبرداری',
  'Inappropriate content': 'محتوای نامناسب',
  'Something else': 'چیز دیگر',
  'Ads, repeated posts or misleading links': 'تبلیغ، پست تکراری یا پیوند گمراه‌کننده',
  'Fake offers, phishing or pump-and-dump': 'پیشنهاد جعلی، فیشینگ یا فریب مالی',
  'Harassment': 'آزار',
  'Targets or bullies someone': 'کسی را هدف می‌گیرد یا آزار می‌دهد',
  'Hate or abuse': 'نفرت‌پراکنی یا توهین',
  'Hateful, violent or threatening': 'نفرت‌انگیز، خشن یا تهدیدآمیز',
  'Inappropriate': 'نامناسب',
  'Sexual, graphic or otherwise unsuitable': 'جنسی، خشن یا نامناسب',
  'Tell the admins what is wrong': 'به مدیران بگویید چه مشکلی دارد',
  'Question': 'پرسش',
  'Answered': 'پاسخ داده شد',
  'Requested': 'درخواست شد',
  'Message': 'پیام',
  'Bars': 'میله‌ای',
  'Line': 'خطی',
  'Line chart': 'نمودار خطی',
  'Bar chart': 'نمودار میله‌ای',
  'Asia': 'آسیا',
  'Off': 'خاموش',
  'this app': 'این برنامه',
  'Paste the server’s https address.': 'نشانی https سرور را بچسبانید.',
  'Paste the client id you created first.': 'اول client id را که ساخته‌اید بچسبانید.',
  'Enter the username and password first.': 'اول نام کاربری و رمز را وارد کنید.',
  'Paste the key first.': 'اول کلید را بچسبانید.',
  'This app shows its results in its own screen, which runs in the web, Android, iOS and macOS versions of Tooti.':
      'این برنامه نتیجه را در صفحه‌ی خودش نشان می‌دهد که در نسخه‌های وب، اندروید، iOS و مک طوطی اجرا می‌شود.',
  'Reload app': 'بارگذاری دوباره‌ی برنامه',
  'Could not load the app': 'برنامه بار نشد',
  'Retry': 'دوباره',
  'This app has no screen.': 'این برنامه صفحه ندارد.',
  'Voice is not set up on this node. Ask an admin to enable speech and transcription under Admin → AI → Voice.':
      'صدا روی این گره راه‌اندازی نشده است. از مدیر بخواهید در مدیریت ← هوش مصنوعی ← صدا، گفتار و رونویسی را روشن کند.',
  'Connect messengers': 'اتصال پیام‌رسان‌ها',
  'Close messengers': 'بستن پیام‌رسان‌ها',
  'Select': 'انتخاب',
  'Pan': 'جابه‌جایی',
  'Text': 'متن',
  'Post': 'پست',
  '// Paste or write code': '// کد را بنویسید یا بچسبانید',
  'Not connected': 'وصل نیست',
  'OK': 'باشه',
};
