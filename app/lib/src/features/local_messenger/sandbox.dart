/// Where a plugin runs: a hidden, sandboxed web view. A headless web view on a phone or desktop
/// (`flutter_inappwebview`); on the web a hidden iframe with `sandbox="allow-scripts"` (an opaque
/// origin, so it cannot read the app's storage, cookies or DOM). The page's own policy
/// (`sandbox_html.dart`) forbids every network call; the only way out is the RPC.
library;

export 'sandbox_io.dart' if (dart.library.js_interop) 'sandbox_web.dart';
