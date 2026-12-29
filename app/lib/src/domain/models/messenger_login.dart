import 'messenger_find.dart';
import 'messenger_group.dart';
import 'messenger_json.dart';

class LoginFlow {
  const LoginFlow({required this.id, required this.name, this.description = ''});
  final String id;
  final String name;
  final String description;
  factory LoginFlow.fromJson(Map<String, dynamic> j) =>
      LoginFlow(id: messengerStr(j['id']), name: messengerStr(j['name']), description: messengerStr(j['description']));
}

class MessengerLogin {
  const MessengerLogin({
    required this.id,
    required this.name,
    required this.state,
    this.platform = '',
    this.phone = '',
    this.email = '',
    this.username = '',
    this.agentsOutside,
  });
  final String id;
  final String name;

  /// CONNECTED, CONNECTING, TRANSIENT_DISCONNECT, BAD_CREDENTIALS, …
  final String state;
  final String platform;
  final String phone;
  final String email;
  final String username;

  /// Whether agents answer what the person writes in the messenger's own app. Null: they cannot on this account.
  final bool? agentsOutside;

  bool get connected => state == 'CONNECTED';
  bool get needsAttention => state == 'BAD_CREDENTIALS' || state == 'UNKNOWN_ERROR' || state == 'LOGGED_OUT';

  /// What to call the account: its name, else whatever identifies it.
  String get label => [name, username, phone, email, id].firstWhere((s) => s.isNotEmpty);

  factory MessengerLogin.fromJson(Map<String, dynamic> j, {String platform = ''}) => MessengerLogin(
    id: messengerStr(j['id']),
    name: messengerStr(j['name']),
    state: messengerStr(j['state']),
    platform: messengerStr(j['platform']).isEmpty ? platform : messengerStr(j['platform']),
    phone: messengerStr(j['phone']),
    email: messengerStr(j['email']),
    username: messengerStr(j['username']),
    agentsOutside: j['agents_outside'] is bool ? j['agents_outside'] as bool : null,
  );
}

class StartChatInfo {
  const StartChatInfo({this.supported = false, this.kind = '', this.hint = '', this.example = ''});
  final bool supported;
  final String kind;
  final String hint;
  final String example;
  factory StartChatInfo.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return StartChatInfo(
      supported: messengerBool(j['supported']),
      kind: messengerStr(j['kind']),
      hint: messengerStr(j['hint']),
      example: messengerStr(j['example']),
    );
  }
}

/// One network as the gateway lists it.
class MessengerPlatform {
  const MessengerPlatform({
    required this.id,
    required this.name,
    required this.state,
    required this.support,
    this.reason = '',
    this.requires = const [],
    this.startChat = const StartChatInfo(),
    this.webview = false,
    this.groups = const GroupSupport(),
    this.flows = const [],
    this.logins = const [],
    this.error = '',
    this.onDevice = false,
    this.finds = const [],
    this.places = const [],
  });
  final String id;
  final String name;

  /// A network whose client runs on this device (local mode), not on the node.
  final bool onDevice;

  /// up, down, error, disabled or unsupported.
  final String state;

  /// supported, experimental or unsupported.
  final String support;
  final String reason;
  final List<String> requires;
  final StartChatInfo startChat;
  final bool webview;

  /// What a person can change about a group of this network (what its bridge takes).
  final GroupSupport groups;
  final List<LoginFlow> flows;
  final List<MessengerLogin> logins;
  final String error;

  /// What the network can be searched for from Explore. Empty when the node cannot search it.
  final List<FindOffer> finds;

  /// What it has to read besides chats ([Places]): a feed, stories, reels. Empty for a network of chats only.
  final List<String> places;

  bool get isUp => state == 'up';
  bool get canLogin => isUp && flows.isNotEmpty;

  factory MessengerPlatform.fromJson(Map<String, dynamic> j) {
    final id = messengerStr(j['id']);
    return MessengerPlatform(
      id: id,
      name: messengerStr(j['name']),
      state: messengerStr(j['state']),
      support: messengerStr(j['support']),
      reason: messengerStr(j['reason']),
      requires: [for (final r in (j['requires'] as List? ?? const [])) '$r'],
      startChat: StartChatInfo.fromJson(j['start_chat']),
      webview: messengerBool(j['webview']),
      groups: GroupSupport.fromJson(j['groups']),
      flows: messengerList(j['flows'], LoginFlow.fromJson),
      logins: messengerList(j['logins'], (m) => MessengerLogin.fromJson(m, platform: id)),
      error: messengerStr(j['error']),
      finds: messengerList(j['finds'], FindOffer.fromJson),
      places: [for (final p in (j['places'] as List? ?? const [])) '$p'],
    );
  }
}

class LoginOption {
  const LoginOption(this.id, this.name);
  final String id;
  final String name;
}

class LoginField {
  const LoginField({
    required this.id,
    required this.type,
    required this.name,
    this.description = '',
    this.defaultValue = '',
    this.placeholder = '',
    this.optional = false,
    this.pattern = '',
    this.options = const [],
  });
  final String id;

  /// username, phone_number, email, password, 2fa_code, token, url, domain, select.
  final String type;
  final String name;
  final String description;
  final String defaultValue;
  final String placeholder;
  final bool optional;
  final String pattern;
  final List<LoginOption> options;

  bool get secret => type == 'password' || type == 'token';

  factory LoginField.fromJson(Map<String, dynamic> j) => LoginField(
    id: messengerStr(j['id']),
    type: messengerStr(j['type']),
    name: messengerStr(j['name']),
    description: messengerStr(j['description']),
    defaultValue: messengerStr(j['default']),
    placeholder: messengerStr(j['placeholder']),
    optional: messengerBool(j['optional']),
    pattern: messengerStr(j['pattern']),
    options: messengerList(j['options'], (o) => LoginOption(messengerStr(o['id']), messengerStr(o['name']))),
  );
}

class LoginDisplay {
  const LoginDisplay({required this.kind, this.data = '', this.imageUrl = ''});

  /// qr, emoji, code, link or nothing.
  final String kind;
  final String data;
  final String imageUrl;
  factory LoginDisplay.fromJson(Map<String, dynamic> j) => LoginDisplay(
    kind: messengerStr(j['kind']),
    data: messengerStr(j['data']),
    imageUrl: messengerStr(j['image_url']),
  );
}

/// One way a value of a cookie step can be had (a cookie, a header, ...).
class CookieSource {
  const CookieSource({required this.type, required this.name, this.cookieDomain = '', this.requestUrlRegex = ''});
  final String type;
  final String name;
  final String cookieDomain;
  final String requestUrlRegex;
  factory CookieSource.fromJson(Map<String, dynamic> j) => CookieSource(
    type: messengerStr(j['type']),
    name: messengerStr(j['name']),
    cookieDomain: messengerStr(j['cookie_domain']),
    requestUrlRegex: messengerStr(j['request_url_regex']),
  );
}

/// One value the bridge needs from the page, submitted under [id].
class CookieField {
  const CookieField({required this.id, this.required = false, this.sources = const [], this.pattern = ''});
  final String id;
  final bool required;
  final List<CookieSource> sources;
  final String pattern;
  factory CookieField.fromJson(Map<String, dynamic> j) => CookieField(
    id: messengerStr(j['id']),
    required: messengerBool(j['required']),
    sources: messengerList(j['sources'], CookieSource.fromJson),
    pattern: messengerStr(j['pattern']),
  );
}

/// A cookie to set in the web view before it loads the page.
class InitialCookie {
  const InitialCookie({
    required this.name,
    required this.value,
    required this.domain,
    this.path = '/',
    this.secure = true,
    this.httpOnly = false,
  });
  final String name;
  final String value;
  final String domain;
  final String path;
  final bool secure;
  final bool httpOnly;
  factory InitialCookie.fromJson(Map<String, dynamic> j) => InitialCookie(
    name: messengerStr(j['name']),
    value: messengerStr(j['value']),
    domain: messengerStr(j['domain']),
    path: j['path'] is String && (j['path'] as String).isNotEmpty ? j['path'] as String : '/',
    secure: j['secure'] == null ? true : messengerBool(j['secure']),
    httpOnly: messengerBool(j['http_only']),
  );
}

/// A step that has the person sign in on a web page and hand back what it stored.
class LoginCookies {
  const LoginCookies({
    required this.url,
    this.fields = const [],
    this.userAgent = '',
    this.waitForUrlPattern = '',
    this.extractJs = '',
    this.hidden = false,
    this.jsRequired = false,
    this.initialCookies = const [],
  });
  final String url;
  final List<InitialCookie> initialCookies;
  final String userAgent;
  final String waitForUrlPattern;
  final String extractJs;
  final bool hidden;

  /// The bridge says the page's script must run to get a value: pasting cannot do that.
  final bool jsRequired;
  final List<CookieField> fields;
  factory LoginCookies.fromJson(Map<String, dynamic> j) => LoginCookies(
    url: messengerStr(j['url']),
    userAgent: messengerStr(j['user_agent']),
    waitForUrlPattern: messengerStr(j['wait_for_url_pattern']),
    extractJs: messengerStr(j['extract_js']),
    hidden: messengerBool(j['hidden']),
    jsRequired: messengerBool(j['js_required']),
    fields: messengerList(j['fields'], CookieField.fromJson),
    initialCookies: messengerList(j['initial_cookies'], InitialCookie.fromJson),
  );
}

/// What the node says about its sign-in browser: where it is, its size, and why it stopped.
class BrowserStatus {
  const BrowserStatus({
    required this.state,
    this.host = '',
    this.reason = '',
    this.notice = '',
    this.width = 0,
    this.height = 0,
  });

  /// starting, waiting, done, failed or closed.
  final String state;
  final String host;
  final String reason;
  final String notice;
  final int width;
  final int height;
  factory BrowserStatus.fromJson(Map<String, dynamic> j) => BrowserStatus(
    state: messengerStr(j['state']),
    host: messengerStr(j['host']),
    reason: messengerStr(j['reason']),
    notice: messengerStr(j['notice']),
    width: j['w'] is num ? (j['w'] as num).toInt() : 0,
    height: j['h'] is num ? (j['h'] as num).toInt() : 0,
  );
}

/// A sign-in browser the node opened: the one-time ticket for its window and what it says.
class BrowserSession {
  const BrowserSession({
    required this.session,
    required this.url,
    required this.status,
    this.hint = '',
    this.process = '',
  });
  final String session;

  /// The window's WebSocket address, ticket included.
  final String url;
  final BrowserStatus status;
  final String hint;

  /// Set for a local-mode handoff: the process to take the values from.
  final String process;
  factory BrowserSession.fromJson(Map<String, dynamic> j, String url) => BrowserSession(
    session: messengerStr(j['session']),
    url: url,
    status: j['status'] is Map
        ? BrowserStatus.fromJson((j['status'] as Map).cast())
        : const BrowserStatus(state: 'starting'),
    hint: messengerStr(j['hint']),
    process: messengerStr(j['process']),
  );
}

/// One step of a login. The bridge drives it: the app only draws what the
/// step asks for and sends back what it asked, so a bridge that changes its
/// login does not need a new client.
class LoginStep {
  const LoginStep({
    required this.processId,
    required this.stepId,
    required this.type,
    this.platform = '',
    this.instructions = '',
    this.canCancel = false,
    this.fields = const [],
    this.display,
    this.cookies,
    this.loginId = '',
  });
  final String processId;
  final String stepId;

  /// user_input, display_and_wait, cookies, client_http, webauthn or complete.
  final String type;
  final String platform;
  final String instructions;
  final bool canCancel;
  final List<LoginField> fields;
  final LoginDisplay? display;
  final LoginCookies? cookies;
  final String loginId;

  bool get done => type == 'complete';

  /// The web page this step asks the person to open first, if any.
  String? get link => display?.kind == 'link' && display!.data.startsWith('https://') ? display!.data : null;

  factory LoginStep.fromJson(Map<String, dynamic> j, {String platform = ''}) => LoginStep(
    processId: messengerStr(j['process_id']),
    stepId: messengerStr(j['step_id']),
    type: messengerStr(j['type']),
    platform: platform,
    instructions: messengerStr(j['instructions']),
    canCancel: messengerBool(j['can_cancel']),
    fields: messengerList(j['fields'], LoginField.fromJson),
    display: j['display'] is Map ? LoginDisplay.fromJson((j['display'] as Map).cast()) : null,
    cookies: j['cookies'] is Map ? LoginCookies.fromJson((j['cookies'] as Map).cast()) : null,
    loginId: messengerStr(j['login_id']),
  );
}
