import 'dart:convert';
import 'dart:io';

import 'package:buddy/src/domain/models/messenger_login.dart';
import 'package:buddy/src/features/messengers/presentation/login/embedded_login.dart';
import 'package:flutter_test/flutter_test.dart';

/// Real steps captured from the node's bridges (the same fixtures the Expo client tests against).
LoginStep fixture(String name) {
  final j = jsonDecode(File('test/fixtures/messenger_steps/$name.json').readAsStringSync()) as Map<String, dynamic>;
  return LoginStep.fromJson((j['step'] ?? j) as Map<String, dynamic>);
}

EmbedPlan planOf(String name) {
  final r = embedPlan(fixture(name).cookies);
  expect(r.ok, isTrue, reason: '$name: ${r.reason}');
  return r.plan!;
}

void main() {
  test('a hidden step (Google Messages\' BotGuard check) is a plan for the node\'s browser, not a paste box', () {
    const c = LoginCookies(
      url: 'https://messages.google.com/web/config',
      hidden: true,
      extractJs: '({a: 1})',
      fields: [
        CookieField(
          id: 'botguard_token',
          required: true,
          sources: [CookieSource(type: 'special', name: 'fi.mau.gmessages.botguard_token')],
        ),
      ],
    );
    final r = embedPlan(c);
    expect(r.ok, isTrue, reason: r.reason);
    expect(r.plan!.hidden, isTrue);
    expect(r.plan!.hint, isEmpty); // no sign-in to warn about
  });

  test('the captured cookie steps are all signed in to by the app', () {
    for (final f in [
      'facebook.facebook.start',
      'facebook.messenger.start',
      'instagram.instagram.start',
      'twitter.cookies.start',
      'slack.token.start',
      'linkedin.cookies.start',
      'gmessages.google.start',
      'gvoice.cookies.start',
      'instagram.instagram-password.answer',
    ]) {
      expect(embedPlan(fixture(f).cookies).ok, isTrue, reason: f);
    }
  });

  test('Google: the person is told first that Google may refuse, and its pages are allowed', () {
    final g = planOf('gmessages.google.start');
    expect(g.hint, contains('Paste instead'));
    expect(allowedUrl('https://accounts.google.com/v3/signin', g), isTrue);
    expect(allowedUrl('https://messages.google.com/web/config', g), isTrue);
  });

  test('Facebook: only the network’s own https pages, signed in once xs exists and the page says so', () {
    final fb = planOf('facebook.facebook.start');
    expect(fb.userAgent, contains('Chrome/'));
    expect(fb.hosts, contains('facebook.com'));
    expect(allowedUrl('https://m.facebook.com/login', fb), isTrue);
    expect(allowedUrl('https://evil.example/', fb), isFalse);
    expect(allowedUrl('http://www.facebook.com/', fb), isFalse, reason: 'https only');
    expect(allowedUrl('https://facebook.com.evil.example/', fb), isFalse);
    final jar = [const JarCookie('datr', 'd', '.facebook.com'), const JarCookie('c_user', '100', '.facebook.com')];
    var r = finished(fb, url: 'https://www.facebook.com/', jar: jar);
    expect(r.missing, ['xs']);
    expect(r.done, isFalse);
    jar.add(const JarCookie('xs', '12%3Aabc', '.facebook.com'));
    expect(
      finished(fb, url: 'https://www.facebook.com/login/?next=1', jar: jar).done,
      isFalse,
      reason: 'values found but still on the login page',
    );
    expect(
      finished(fb, url: 'https://www.facebook.com/login/?next=1', jar: jar, force: true).done,
      isTrue,
      reason: 'the person says they are signed in',
    );
    r = finished(fb, url: 'https://www.facebook.com/messages/t/123/', jar: jar);
    expect(r.done, isTrue);
    expect(r.values, {'xs': '12%3Aabc', 'c_user': '100', 'datr': 'd'});
  });

  test('Slack: the token comes from the script, the d cookie from the store', () {
    final s = planOf('slack.token.start');
    expect(s.extractJs, isNotEmpty);
    expect(allowedUrl('https://app.slack.com/client/T1/C1', s), isTrue);
    final jar = [const JarCookie('d', 'xoxd-abc%2B', '.slack.com')];
    expect(finished(s, url: 'https://app.slack.com/', jar: jar).missing, ['auth_token']);
    final r = finished(s, url: 'https://app.slack.com/', jar: jar, extracted: {'auth_token': 'xoxc-1'});
    expect(r.done, isTrue);
    expect(r.values, {'auth_token': 'xoxc-1', 'cookie_token': 'xoxd-abc%2B'});
  });

  test('X names no cookie domain: any jar cookie of that name counts', () {
    final x = planOf('twitter.cookies.start');
    final r = finished(
      x,
      url: 'https://x.com/home',
      jar: [const JarCookie('ct0', 'a', '.x.com'), const JarCookie('auth_token', 'b', '.x.com')],
    );
    expect(r.done, isTrue);
  });

  test('Instagram’s CAPTCHA: the script’s answer is the whole step', () {
    final c = planOf('instagram.instagram-password.answer');
    expect(
      finished(
        c,
        url: 'https://www.instagram.com/accounts/login/',
        jar: [],
        extracted: {'captcha_token': 'tok'},
      ).values,
      {'captcha_token': 'tok'},
    );
  });

  test('LinkedIn: the headers its page sends plus a Cookie header made from the store', () {
    final li = planOf('linkedin.cookies.start');
    expect(li.waitForUrlPattern, r'^https://www\.linkedin\.com/feed.*$');
    expect(li.headers.map((h) => h.header).toSet(), {
      'sec-ch-prefers-color-scheme',
      'sec-ch-ua',
      'sec-ch-ua-mobile',
      'sec-ch-ua-platform',
      'user-agent',
      'x-li-page-instance',
      'x-li-track',
    });
    expect(li.cookieUrls, contains('https://www.linkedin.com/'));
    final jar = [
      const JarCookie('li_at', 'AQ', '.linkedin.com'),
      const JarCookie('JSESSIONID', '"ajax:1"', '.www.linkedin.com'),
      const JarCookie('JSESSIONID', '"ajax:1"', '.www.linkedin.com'),
    ];
    final headers = {
      'fi.mau.linkedin.login.x_li_track': '{"clientVersion":"1"}',
      'fi.mau.linkedin.login.x_li_page_instance': 'urn:li:page:d_flagship3_feed;x',
    };
    final ex = {'fi.mau.linkedin.login.header.user-agent': 'UA/1'};
    expect(
      finished(li, url: 'https://www.linkedin.com/login', jar: jar, extracted: ex, headers: headers).done,
      isFalse,
      reason: 'not on the feed yet',
    );
    final r = finished(li, url: 'https://www.linkedin.com/feed/', jar: jar, extracted: ex, headers: headers);
    expect(r.done, isTrue);
    expect(r.values['fi.mau.linkedin.login.cookie_header'], 'li_at=AQ; JSESSIONID="ajax:1"');
    expect(r.values['fi.mau.linkedin.login.header.user-agent'], 'UA/1');
    expect(
      finished(
        li,
        url: 'https://www.linkedin.com/feed/',
        jar: jar,
        extracted: ex,
        headers: {...headers, 'fi.mau.linkedin.login.x_li_track': 'no'},
      ).done,
      isFalse,
      reason: 'a header that does not fit the field’s pattern is not taken',
    );
  });

  test('origin of a request regex', () {
    expect(originOfRegex(r'^https://www\.linkedin\.com/'), 'https://www.linkedin.com');
    expect(originOfRegex('https://www.linkedin.com'), 'https://www.linkedin.com');
    expect(originOfRegex(r'^https://.+?\.slack\.com/api/'), isNull);
  });

  test('Discord: the Authorization header of its API requests answers the token field', () {
    final dc = clientPlan(fixture('discord.token.start'));
    expect(dc, isNotNull);
    expect(dc!.submit, LoginSubmit.userInput);
    expect(finished(dc, url: 'https://discord.com/channels/@me', jar: [], headers: {'token': 'Bot abc'}).done, isFalse);
    final token = ['MTIzNDU2Nzg5MDEyMzQ1Njc4', 'GhIJkl', 'abcdefghijklmnopqrstuvwxyz0'].join('.');
    expect(finished(dc, url: 'https://discord.com/channels/@me', jar: [], headers: {'token': token}).values, {
      'token': token,
    });
    expect(allowedUrl('https://evil.example/', dc), isFalse);
  });

  test('a cookie is judged by the node after it decodes it, so the encoded value is not held to the pattern', () {
    const f = CookieField(
      id: 'a',
      required: true,
      pattern: r'^xoxd-[a-z+]+$',
      sources: [CookieSource(type: 'cookie', name: 'd')],
    );
    expect(collect([f], [const JarCookie('d', 'xoxd-a%2B')], {}).missing, isEmpty);
  });

  test('small rules', () {
    expect(baseDomain('www.messenger.com'), 'messenger.com');
    expect(baseDomain('.slack.com'), 'slack.com');
    expect(urlMatches('', 'https://a/'), isTrue);
    expect(urlMatches('(', 'https://a/'), isTrue, reason: 'an unreadable pattern does not hold the person back');
    const f = CookieField(
      id: 'a',
      required: true,
      pattern: '^x',
      sources: [CookieSource(type: 'special', name: 'a')],
    );
    expect(collect([f], [], {'a': 'y'}).missing, ['a'], reason: 'a script value against the field’s pattern');
    const g = CookieField(
      id: 'a',
      sources: [CookieSource(type: 'cookie', name: 'a', cookieDomain: 'facebook.com')],
    );
    expect(
      collect([g], [const JarCookie('a', 'v', '.other.com')], {}).values['a'],
      isNull,
      reason: 'a cookie of another domain is not this one',
    );
    expect(headerHook(const [], 'n'), isNull);
  });

  test('the script wrapper and the page’s messages', () {
    final js = extractScript('new Promise(r => r({a: 1}))', 'n0nce');
    expect(js, contains('"n0nce"'));
    expect(js.trim(), endsWith('true;'));
    final ok = readMessage(
      jsonEncode({
        'nonce': 'n',
        'type': 'extract',
        'value': {'a': '1'},
      }),
      'n',
    );
    expect(ok, isA<ExtractMessage>());
    expect((ok as ExtractMessage).value, {'a': '1'});
    expect(
      readMessage(jsonEncode({'nonce': 'other', 'type': 'extract', 'value': <String, Object>{}}), 'n'),
      isNull,
      reason: 'a message without this attempt’s nonce is ignored',
    );
    expect(readMessage('not json', 'n'), isNull);
    expect(readMessage(jsonEncode({'nonce': 'n', 'type': 'extract', 'value': 'str'}), 'n'), isNull);
    expect(
      readMessage(
        jsonEncode({
          'nonce': 'n',
          'type': 'headers',
          'value': {'a': 'b', 'c': 1},
        }),
        'n',
      ),
      isA<HeadersMessage>().having((m) => m.value, 'value', {'a': 'b'}),
    );
  });
}
