import '../mini_app/telegram_links.dart';

/// What a link to a messenger leads to, in the words the node takes.
class MessengerLink {
  const MessengerLink(this.platform, this.how, this.target, {this.message = ''});
  final String platform;
  final LinkOpens how;
  final String target;

  /// The message the link points at, when it points at one.
  final String message;
}

enum LinkOpens {
  /// A public chat or an invitation: looked at before joining.
  look,

  /// A person: the direct chat with them.
  start,

  /// A page Buddy draws itself.
  page,
}

final _digits = RegExp(r'^\d{6,15}$');
final _username = RegExp(r'^[A-Za-z][A-Za-z0-9_]{3,31}$');
final _code = RegExp(r'^[A-Za-z0-9_-]{8,}$');

/// Reads a link of a messenger; null when it is none, or leads to something only the network's own app shows.
MessengerLink? messengerLinkOf(Uri u) {
  if (u.scheme != 'https' && u.scheme != 'http') return null;
  final List<String> p;
  final Map<String, String> q;
  try {
    p = [
      for (final s in u.pathSegments)
        if (s.isNotEmpty) s,
    ];
    q = u.queryParameters;
  } on FormatException {
    return null; // a broken percent sign
  }
  switch (u.host.toLowerCase()) {
    case 't.me' || 'telegram.me' || 'telegram.dog':
      return _telegram(p, q);
    case 'chat.whatsapp.com':
      final code = p.firstOrNull == 'invite' ? p.skip(1).firstOrNull : p.firstOrNull;
      return code != null && _code.hasMatch(code) ? MessengerLink('whatsapp', LinkOpens.look, 'invite:$code') : null;
    case 'whatsapp.com' || 'www.whatsapp.com':
      return p.length >= 2 && p[0] == 'channel' && _code.hasMatch(p[1])
          ? MessengerLink('whatsapp', LinkOpens.look, 'channel:${p[1]}')
          : null;
    case 'wa.me':
      return p.length == 1 ? _number('whatsapp', p[0]) : null;
    case 'api.whatsapp.com':
      return p.firstOrNull == 'send' ? _number('whatsapp', q['phone'] ?? '') : null;
    case 'signal.me':
      // #p/ is a number, #eu/ a username.
      return u.fragment.startsWith('p/') || u.fragment.startsWith('eu/')
          ? MessengerLink('signal', LinkOpens.start, '$u')
          : null;
    default:
      final target = blueskyTarget('$u');
      return target.isEmpty ? null : MessengerLink('bluesky', LinkOpens.page, target);
  }
}

MessengerLink? _number(String platform, String typed) {
  final n = typed.replaceAll(RegExp(r'[\s+()-]'), '');
  return _digits.hasMatch(n) ? MessengerLink(platform, LinkOpens.start, '+$n') : null;
}

MessengerLink? _telegram(List<String> path, Map<String, String> q) {
  var p = path;
  if (p.firstOrNull == 's') p = p.skip(1).toList(); // the web preview of a channel
  if (p.isEmpty) return null;
  final first = p[0];
  if (first.startsWith('+')) {
    final rest = first.substring(1);
    if (_digits.hasMatch(rest)) return MessengerLink('telegram', LinkOpens.start, '+$rest');
    return _code.hasMatch(rest) ? MessengerLink('telegram', LinkOpens.look, '+$rest') : null;
  }
  if (first == 'joinchat') {
    return p.length > 1 && _code.hasMatch(p[1]) ? MessengerLink('telegram', LinkOpens.look, '+${p[1]}') : null;
  }
  if (!_username.hasMatch(first) || telegramReserved.contains(first.toLowerCase())) return null;
  // What a bot is started with, a video chat or a boost is for Telegram's own app.
  if (const [
    'start',
    'startgroup',
    'startchannel',
    'startapp',
    'voicechat',
    'videochat',
    'livestream',
    'boost',
    'story',
  ].any(q.containsKey)) {
    return null;
  }
  if (p.length == 1) return MessengerLink('telegram', LinkOpens.look, '@$first');
  final post = p.last; // name/12, or name/topic/12
  return p.length <= 3 && RegExp(r'^\d+$').hasMatch(post)
      ? MessengerLink('telegram', LinkOpens.look, '@$first', message: post)
      : null;
}

/// What a bsky.app address shows, as `messenger.page` takes it; empty when it is none Buddy can draw.
String blueskyTarget(String url) {
  final u = Uri.tryParse(url);
  if (u == null || (u.host != 'bsky.app' && u.host != 'www.bsky.app')) return '';
  final List<String> p;
  try {
    p = [
      for (final s in u.pathSegments)
        if (s.isNotEmpty) s,
    ];
  } on FormatException {
    return ''; // a broken percent sign
  }
  return switch (p) {
    ['profile', final who] => who,
    ['profile', final who, 'post', final key] => 'at://$who/app.bsky.feed.post/$key',
    ['profile', final who, 'feed', final key] => 'at://$who/app.bsky.feed.generator/$key',
    ['profile', final who, 'lists', final key] => 'at://$who/app.bsky.graph.list/$key',
    ['starter-pack' || 'start', final who, final key] => 'at://$who/app.bsky.graph.starterpack/$key',
    ['hashtag', final tag] => '#$tag',
    _ => '',
  };
}
