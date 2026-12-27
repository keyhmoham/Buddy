import 'dart:convert';

import '../../../../core/l10n/l10n.dart';
import '../../../../domain/models/messenger_login.dart';

/// The logic of signing in inside the app: a `cookies` step the bridge describes (the page to
/// open, the cookies and values it wants, a script to run, the address that means "signed in")
/// read as a plan for a web view, and the judging of what the web view has found.
///
/// Pure, so it is tested without a web view; the web view only feeds it. A port of the Expo
/// client's `embeddedLogin.ts`, same rules.

/// One request header to note: the field it fills, the header (lower case), the requests it is
/// read from, and what a good value looks like.
class HeaderRule {
  const HeaderRule({required this.field, required this.header, required this.urlRegex, this.pattern = ''});
  final String field;
  final String header;
  final String urlRegex;
  final String pattern;

  Map<String, dynamic> toJson() => {
    'field': field,
    'header': header,
    'urlRegex': urlRegex,
    if (pattern.isNotEmpty) 'pattern': pattern,
  };
}

/// How the values go to the node: as the cookies step's answer, or as a form's answers.
enum LoginSubmit { cookies, userInput }

class EmbedPlan {
  const EmbedPlan({
    required this.url,
    this.userAgent = '',
    this.initialCookies = const [],
    required this.fields,
    this.extractJs = '',
    this.waitForUrlPattern = '',
    required this.hosts,
    required this.cookieUrls,
    this.submit = LoginSubmit.cookies,
    this.headers = const [],
    this.hint = '',
    this.hidden = false,
  });

  final String url;
  final String userAgent;
  final List<InitialCookie> initialCookies;
  final List<CookieField> fields;
  final String extractJs;
  final String waitForUrlPattern;

  /// Registrable domains the web view may show (the page's own and the ones its cookies belong to).
  final List<String> hosts;

  /// Addresses to ask the cookie store about.
  final List<String> cookieUrls;
  final LoginSubmit submit;

  /// Request headers a field wants (LinkedIn's X-LI-Track, Discord's Authorization): a script in the page notes them.
  final List<HeaderRule> headers;

  /// A page the bridge wants run unseen (Google Messages' BotGuard check): nothing to sign in to, so a web view in the app cannot
  /// do it (it needs the cookies of the step before); the node's browser runs it, on any device.
  final bool hidden;

  /// Something to tell the person before they start.
  final String hint;
}

/// Either a plan or the reason this step stays on the paste box.
class Embeddable {
  const Embeddable.ok(EmbedPlan this.plan) : reason = '';
  const Embeddable.no(this.reason) : plan = null;
  final EmbedPlan? plan;
  final String reason;
  bool get ok => plan != null;
}

/// Google's own words: it "may block sign-ins from browsers that are embedded in a different
/// application" (support.google.com/accounts/answer/7675428).
String get googleHint => appL10n.googleEmbeddedSignInHint;

/// `www.facebook.com` → `facebook.com`: the last two labels, right for every network this app signs in to.
String baseDomain(String host) {
  final labels = host.replaceFirst(RegExp(r'^\.'), '').toLowerCase().split('.').where((l) => l.isNotEmpty).toList();
  return labels.length <= 2 ? labels.join('.') : labels.sublist(labels.length - 2).join('.');
}

String _hostOf(String url) {
  final m = RegExp(r'^https://([^/:?#]+)', caseSensitive: false).firstMatch(url);
  return m == null ? '' : m.group(1)!.toLowerCase();
}

String _originOf(String url) {
  final m = RegExp(r'^https://[^/?#]+', caseSensitive: false).firstMatch(url);
  return m == null ? '' : m.group(0)!;
}

bool _obtainable(CookieField f, bool hasScript) {
  return f.sources.any(
    (s) =>
        s.type == 'cookie' ||
        (s.type == 'request_header' && s.requestUrlRegex.isNotEmpty) ||
        (hasScript && (s.type == 'special' || s.type == 'local_storage' || s.type == 'request_body')),
  );
}

/// Reads a cookies step as a plan for a web view, or says why this one stays on the paste box.
Embeddable embedPlan(LoginCookies? cookies) {
  if (cookies == null || cookies.url.isEmpty) return const Embeddable.no('The step names no page.');
  if (!cookies.url.startsWith('https://')) return const Embeddable.no('The page is not https.');
  final host = _hostOf(cookies.url);
  final script = cookies.extractJs.trim().isNotEmpty;
  final required = cookies.fields.where((f) => f.required).toList();
  if (required.isEmpty) return const Embeddable.no('No required value.');
  for (final f in required) {
    if (!_obtainable(f, script)) return Embeddable.no('${f.id} has no source a web view can read.');
  }
  final domains = <String>{baseDomain(host)};
  final cookieUrls = <String>{'${_originOf(cookies.url)}/'};
  final headers = <HeaderRule>[];
  for (final f in cookies.fields) {
    for (final s in f.sources) {
      if (s.type == 'request_header' && s.requestUrlRegex.isNotEmpty && s.name.toLowerCase() != 'cookie') {
        headers.add(
          HeaderRule(field: f.id, header: s.name.toLowerCase(), urlRegex: s.requestUrlRegex, pattern: f.pattern),
        );
      }
      if (s.type == 'request_header' && s.requestUrlRegex.isNotEmpty) {
        final o = originOfRegex(s.requestUrlRegex);
        if (o != null) {
          cookieUrls.add('$o/');
          domains.add(baseDomain(_hostOf('$o/')));
        }
      }
      if (s.type == 'cookie' && s.cookieDomain.isNotEmpty) {
        final d = s.cookieDomain.replaceFirst(RegExp(r'^\.'), '').toLowerCase();
        domains.add(baseDomain(d));
        cookieUrls.add('https://$d/');
      }
    }
  }
  return Embeddable.ok(
    EmbedPlan(
      url: cookies.url,
      userAgent: cookies.userAgent,
      initialCookies: cookies.initialCookies,
      fields: cookies.fields,
      extractJs: script ? cookies.extractJs : '',
      waitForUrlPattern: cookies.waitForUrlPattern,
      hosts: domains.toList(),
      cookieUrls: cookieUrls.toList(),
      headers: headers,
      hint: domains.contains('google.com') && !cookies.hidden ? googleHint : '',
      hidden: cookies.hidden,
    ),
  );
}

/// `^https://www\.linkedin\.com/` → `https://www.linkedin.com`: the address a request's regex is about, when it names one.
String? originOfRegex(String re) {
  final m = RegExp(r'^\^?(https://(?:[A-Za-z0-9-]+(?:\\?\.)?)+)').firstMatch(re);
  if (m == null) return null;
  final o = m.group(1)!.replaceAll(r'\.', '.').replaceFirst(RegExp(r'\.$'), '');
  return _hostOf('$o/').isNotEmpty ? o : null;
}

/// Whether the web view may go to an address: https on one of the network's own domains. The
/// bridge's script runs in the page, so a page of any other site must never get it.
bool allowedUrl(String url, EmbedPlan plan) {
  if (url == 'about:blank') return true;
  final host = _hostOf(url);
  return host.isNotEmpty && plan.hosts.contains(baseDomain(host));
}

/// A cookie as the cookie store gives it.
class JarCookie {
  const JarCookie(this.name, this.value, [this.domain = '']);
  final String name;
  final String value;
  final String domain;
}

bool _domainMatches(String cookieDomain, String want) {
  if (cookieDomain.isEmpty || want.isEmpty) return true;
  return baseDomain(cookieDomain) == baseDomain(want);
}

/// What the web view has found of every field, and which required ones are still missing.
/// Cookies win over the script's value; a script value that fails the field's own pattern counts as missing.
({Map<String, String> values, List<String> missing}) collect(
  List<CookieField> fields,
  List<JarCookie> jar,
  Map<String, dynamic> extracted, [
  Map<String, String> headers = const {},
]) {
  final values = <String, String>{};
  final missing = <String>[];
  for (final f in fields) {
    var v = '';
    var fromCookie = false;
    for (final s in f.sources) {
      if (s.type != 'cookie') continue;
      final hit = jar
          .where((c) => c.name == s.name && c.value.isNotEmpty && _domainMatches(c.domain, s.cookieDomain))
          .toList();
      if (hit.isNotEmpty) {
        v = hit.last.value;
        fromCookie = true;
        break;
      }
    }
    if (v.isEmpty) {
      for (final s in f.sources) {
        if (s.type != 'request_header') continue;
        if (s.name.toLowerCase() == 'cookie') {
          final byName = <String, String>{};
          for (final c in jar) {
            if (c.value.isNotEmpty) byName[c.name] = c.value;
          }
          v = byName.entries.map((e) => '${e.key}=${e.value}').join('; ');
        } else {
          v = headers[f.id] ?? '';
        }
        if (v.isNotEmpty) break;
      }
    }
    if (v.isEmpty && extracted[f.id] is String) v = extracted[f.id] as String;
    // A cookie is sent as the store holds it and the node decodes it before it applies the pattern,
    // so only the script's values are judged here.
    if (v.isNotEmpty && f.pattern.isNotEmpty && !fromCookie) {
      try {
        if (!RegExp(f.pattern).hasMatch(v)) v = '';
      } catch (_) {
        // A pattern this engine cannot read is the network's to enforce.
      }
    }
    if (v.isNotEmpty) {
      values[f.id] = v;
    } else if (f.required) {
      missing.add(f.id);
    }
  }
  return (values: values, missing: missing);
}

bool urlMatches(String pattern, String url) {
  if (pattern.isEmpty) return true;
  try {
    return RegExp(pattern).hasMatch(url);
  } catch (_) {
    return true;
  }
}

/// Whether the person is signed in: every required value is found and the page is the one that
/// means "signed in" (when the bridge names one). [force] (the person says they are signed in) skips the address only.
({bool done, Map<String, String> values, List<String> missing}) finished(
  EmbedPlan plan, {
  required String url,
  required List<JarCookie> jar,
  Map<String, dynamic> extracted = const {},
  Map<String, String> headers = const {},
  bool force = false,
}) {
  final c = collect(plan.fields, jar, extracted, headers);
  final where = force || urlMatches(plan.waitForUrlPattern, url);
  return (done: c.missing.isEmpty && where, values: c.values, missing: c.missing);
}

/// The script the bridge sent, wrapped so what it resolves to comes back to the app with the
/// attempt's nonce, through the `decillionLogin` handler.
String extractScript(String js, String nonce) {
  final n = jsonEncode(nonce);
  return '(function(){var N=$n;function post(o){o.nonce=N;window.flutter_inappwebview.callHandler("decillionLogin",JSON.stringify(o));}'
      'try{Promise.resolve(($js\n)).then(function(v){post({type:"extract",value:v});},function(e){post({type:"extract_error",message:String(e&&e.message||e)});});}'
      'catch(e){post({type:"extract_error",message:String(e&&e.message||e)});}})();true;';
}

/// Runs before the page's own scripts: notes the request headers a field wants, from `fetch` and
/// `XMLHttpRequest`, and tells the app each new one. Only a header that fits the field's pattern
/// is kept, and only for requests to the address the bridge named. Null when no field wants one.
String? headerHook(List<HeaderRule> rules, String nonce) {
  if (rules.isEmpty) return null;
  final r = jsonEncode([for (final x in rules) x.toJson()]);
  final n = jsonEncode(nonce);
  return '(function(){if(window.__decHooked)return;window.__decHooked=true;var N=$n,R=$r,seen={},t=null;\n'
      'function re(s){try{return new RegExp(s)}catch(e){return null}}\n'
      'function flush(){t=null;window.flutter_inappwebview.callHandler("decillionLogin",JSON.stringify({nonce:N,type:"headers",value:seen}));}\n'
      'function note(url,name,value){try{url=new URL(url,location.href).href;name=String(name).toLowerCase();value=String(value);\n'
      'for(var i=0;i<R.length;i++){var r=R[i];if(r.header!==name)continue;var u=re(r.urlRegex);if(!u||!u.test(url))continue;\n'
      'if(r.pattern){var p=re(r.pattern);if(p&&!p.test(value))continue;}\n'
      'if(seen[r.field]!==value){seen[r.field]=value;if(!t)t=setTimeout(flush,200);}}}catch(e){}}\n'
      'function each(h,url){if(!h)return;if(typeof h.forEach==="function"&&!Array.isArray(h)){h.forEach(function(v,k){note(url,k,v)});}\n'
      'else if(Array.isArray(h)){h.forEach(function(p){note(url,p[0],p[1])});}else{Object.keys(h).forEach(function(k){note(url,k,h[k])});}}\n'
      'var of=window.fetch;if(of){window.fetch=function(input,init){try{var url=typeof input==="string"?input:(input&&input.url)||String(input);\n'
      'if(input&&typeof input==="object"&&input.headers)each(input.headers,url);if(init&&init.headers)each(init.headers,url);}catch(e){}return of.apply(this,arguments);};}\n'
      'var xo=XMLHttpRequest.prototype.open,xs=XMLHttpRequest.prototype.setRequestHeader;\n'
      'XMLHttpRequest.prototype.open=function(m,u){this.__decUrl=u;return xo.apply(this,arguments);};\n'
      'XMLHttpRequest.prototype.setRequestHeader=function(k,v){try{note(this.__decUrl||"",k,v);}catch(e){}return xs.apply(this,arguments);};\n'
      '})();true;';
}

/// What the page said, if it was this attempt's script: anything without the nonce is ignored.
sealed class PageMessage {
  const PageMessage();
}

class ExtractMessage extends PageMessage {
  const ExtractMessage(this.value);
  final Map<String, dynamic> value;
}

class HeadersMessage extends PageMessage {
  const HeadersMessage(this.value);
  final Map<String, String> value;
}

class ExtractError extends PageMessage {
  const ExtractError(this.message);
  final String message;
}

PageMessage? readMessage(String data, String nonce) {
  Object? o;
  try {
    o = jsonDecode(data);
  } catch (_) {
    return null;
  }
  if (o is! Map || o['nonce'] != nonce) return null;
  final type = o['type'];
  final value = o['value'];
  if (type == 'extract' && value is Map) return ExtractMessage(value.cast<String, dynamic>());
  if (type == 'headers' && value is Map) {
    return HeadersMessage({
      for (final e in value.entries)
        if (e.value is String) '${e.key}': e.value as String,
    });
  }
  if (type == 'extract_error') return ExtractError('${o['message'] ?? ''}');
  return null;
}

/// Discord's bridge asks for the token as a form field and sends no web page. This watches the
/// page's own `Authorization` header instead (the bridge's docs tell a person to copy it by hand).
/// A guess that the web app still sends it from script after sign-in.
const discordTokenStep = 'fi.mau.discord.login.token';

EmbedPlan? clientPlan(LoginStep step) {
  if (step.type != 'user_input' || step.stepId != discordTokenStep) return null;
  if (!step.fields.any((f) => f.id == 'token')) return null;
  const rule = HeaderRule(
    field: 'token',
    header: 'authorization',
    urlRegex: r'^https://discord\.com/api/',
    pattern: r'^[A-Za-z0-9_.-]{20,}$',
  );
  return EmbedPlan(
    url: 'https://discord.com/login',
    fields: [
      const CookieField(
        id: 'token',
        required: true,
        pattern: r'^[A-Za-z0-9_.-]{20,}$',
        sources: [
          CookieSource(type: 'request_header', name: 'Authorization', requestUrlRegex: r'^https://discord\.com/api/'),
        ],
      ),
    ],
    hosts: ['discord.com'],
    cookieUrls: [],
    submit: LoginSubmit.userInput,
    headers: [rule],
    hint: appL10n.discordSignInHint,
  );
}
