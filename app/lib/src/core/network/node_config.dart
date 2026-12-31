import 'package:flutter/foundation.dart' show kIsWeb;

/// Base URL of the Decillion node the app is a client of. Override at build time with
/// `--dart-define=API_BASE_URL=...` (web/mobile) or edit here. The special
/// value `same-origin` makes a web build call the server it is served from
/// (the docker compose setup serves the app and proxies the API on one origin).
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080');

/// Where Tooti's payments gateway (`gateway/`, `/_tooti/v1`) lives, for Bale
/// (`--dart-define=PAYMENTS_BASE_URL=https://...`). Left empty (or `same-origin`) a web build looks for it
/// on the page's own origin, where Tooti's container proxies `/_tooti/` to it, and a native build has none
/// (give it the gateway's URL). `off` turns Bale payments off for the build. Wherever the gateway is not
/// answering the wallet simply does not offer them. (Messengers are not here: they are the Decillion
/// node's own `messenger` actions, called through the same signed client as everything else.)
const String kPaymentsBaseUrl = String.fromEnvironment('PAYMENTS_BASE_URL');

/// The effective API base URL (resolves `same-origin` on the web).
String resolveApiBaseUrl() {
  if (kApiBaseUrl == 'same-origin' || kApiBaseUrl.isEmpty) {
    return kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8080';
  }
  return kApiBaseUrl;
}

/// The payments gateway's base URL: [kPaymentsBaseUrl] when it is a URL; the page's own origin on the web
/// when it is empty or `same-origin`; null (no Bale payments) on a native build without a URL, or for `off`.
String? resolvePaymentsBaseUrl({String configured = kPaymentsBaseUrl}) {
  final raw = configured.trim();
  if (raw == 'off' || raw == 'none') return null;
  if (raw.isEmpty || raw == 'same-origin') return kIsWeb ? Uri.base.origin : null;
  return raw.replaceAll(RegExp(r'/+$'), '');
}

/// Where this app itself is, without the page that is open in it: in the
/// browser the address of the window names that page too.
Uri get appBase => kIsWeb ? Uri.base.resolve('/') : Uri.base;
