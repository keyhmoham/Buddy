/// Signing in to a network inside the app, on a phone or a desktop that has a web view
/// (`flutter_inappwebview`): the network's own page, the cookies read from the web view's
/// store. The web build has no such view (a page cannot read another site's cookies) and
/// uses the node's browser instead (`RemoteWindow`).
library;

export 'embedded_login_view_io.dart' if (dart.library.js_interop) 'embedded_login_view_web.dart';
