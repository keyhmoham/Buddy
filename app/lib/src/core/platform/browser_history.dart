import 'browser_history_stub.dart' if (dart.library.js_interop) 'browser_history_web.dart' as platform;

/// The browser's own list of visited pages.
class BrowserHistory {
  const BrowserHistory();

  /// The one of the browser the app runs in; null outside a web build.
  static const BrowserHistory? here = platform.inBrowser ? BrowserHistory() : null;

  /// Goes [pages] back (negative) or forward.
  void travel(int pages) => platform.travel(pages);

  /// What the app kept with the entry the browser shows, null on a first
  /// visit.
  Object? get kept => platform.kept();
}
