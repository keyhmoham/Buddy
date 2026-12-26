/// Where sessions are kept: the system keychain on a phone or desktop (`flutter_secure_storage`), and on
/// the web AES-GCM under a non-extractable key held in IndexedDB. The web one protects against reading
/// the browser's files, **not** against script on the page: weaker than a keychain, and the screen says so.
library;

export 'secure_kv_io.dart' if (dart.library.js_interop) 'secure_kv_web.dart';
export 'secure_kv_store.dart';
