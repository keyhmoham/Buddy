/// The view a Telegram mini app runs in, and how it talks to the app.
///
/// * Phone and desktop with a web view (`flutter_inappwebview`: Android, iOS, macOS, Windows): the
///   page is a top-level page of a native web view; the app defines `TelegramWebviewProxy` before
///   the page's scripts run, which is the way Telegram's own mobile apps are reached
///   (https://core.telegram.org/api/web-events), and answers with `Telegram.WebView.receiveEvent`.
/// * Web build: an `<iframe>`; events go both ways by `postMessage` with the `{eventType,
///   eventData}` JSON strings Telegram Web uses. The site must allow being framed from this
///   app's address (some mini apps only allow web.telegram.org).
/// * Linux desktop: no web view; [miniAppFrameSupported] is false and the caller opens the browser.
library;

export 'mini_app_frame_io.dart' if (dart.library.js_interop) 'mini_app_frame_web.dart';
