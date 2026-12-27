/// Telegram's direct mini app links (https://core.telegram.org/api/links#direct-mini-app-links):
/// `t.me/bot/short?startapp=x` is a bot's mini app, `t.me/bot?startapp=x` (or `?startapp` alone,
/// or `&mode=compact`) its main mini app. Returns what the node needs to ask Telegram for the
/// signed address, `bot[/short][?startapp=x]`, or null when the link is anything else (a chat, a
/// post, an invite, a sticker set).
String? telegramMiniAppLink(Uri u) {
  if (u.scheme != 'https' && u.scheme != 'http') return null;
  if (u.host != 't.me' && u.host != 'telegram.me') return null;
  final parts = u.pathSegments.where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty || parts.length > 2) return null;
  final bot = parts[0];
  // Not a username: invites, channels by id, stickers, proxies, shares.
  if (!RegExp(r'^[A-Za-z][A-Za-z0-9_]{3,31}$').hasMatch(bot)) return null;
  if (telegramReserved.contains(bot.toLowerCase())) return null;
  final start = u.queryParameters['startapp'];
  if (parts.length == 2) {
    final short = parts[1];
    // t.me/channel/123 is a post.
    if (!RegExp(r'^[A-Za-z][A-Za-z0-9_]{2,63}$').hasMatch(short)) return null;
    return '$bot/$short${start == null ? '' : '?startapp=${Uri.encodeQueryComponent(start)}'}';
  }
  // A bare bot link is a chat unless it asks for the main mini app.
  if (!u.queryParameters.containsKey('startapp')) return null;
  return '$bot?startapp=${Uri.encodeQueryComponent(start ?? '')}';
}

/// The t.me addresses that lead to something else than an account.
const telegramReserved = {
  'joinchat',
  'addstickers',
  'addemoji',
  'share',
  'proxy',
  'socks',
  'login',
  'iv',
  'c',
  'boost',
  'giftcode',
  'addlist',
  'addtheme',
  'setlanguage',
  'confirmphone',
  'invoice',
  'm',
  'contact',
  'bg',
  'msg',
};
