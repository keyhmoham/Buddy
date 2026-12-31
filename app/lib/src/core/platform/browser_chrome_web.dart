import 'package:web/web.dart' as web;

int? _shown;

/// Sets the page colour the browser reads for its bars: the `theme-color` tag (address bar) and the background of
/// the page itself (Chrome on Android takes the bottom bar from it). [argb] is 0xAARRGGBB; the page is opaque.
void paint(int argb) {
  if (_shown == argb) return;
  _shown = argb;
  final hex = '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  try {
    final head = web.document.head;
    if (head == null) return;
    // Remove every theme-color tag (the page ships one with a fixed colour, perhaps with a media query) and set one.
    final old = web.document.querySelectorAll('meta[name="theme-color"]');
    for (var i = 0; i < old.length; i++) {
      (old.item(i) as web.Element).remove();
    }
    final meta = web.document.createElement('meta') as web.HTMLMetaElement
      ..name = 'theme-color'
      ..content = hex;
    head.append(meta);
    web.document.documentElement?.setAttribute('style', 'background-color:$hex');
    web.document.body?.style.backgroundColor = hex;
    // The splash of the next visit starts in this colour (web/index.html).
    web.window.localStorage.setItem('tooti.page', hex);
  } catch (_) {}
}
