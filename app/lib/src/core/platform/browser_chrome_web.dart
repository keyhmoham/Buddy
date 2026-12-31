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
    // Change the tag that is already in the page, the way Chrome watches for: a tag taken out and put back
    // was not noticed by Chrome on Android. Extra tags (one with a media query would win) are taken out.
    final tags = web.document.querySelectorAll('meta[name="theme-color"]');
    web.HTMLMetaElement? meta;
    for (var i = 0; i < tags.length; i++) {
      final tag = tags.item(i) as web.HTMLMetaElement;
      if (meta == null) {
        meta = tag;
      } else {
        tag.remove();
      }
    }
    if (meta == null) {
      meta = web.document.createElement('meta') as web.HTMLMetaElement..name = 'theme-color';
      head.append(meta);
    }
    meta
      ..removeAttribute('media')
      ..content = hex;
    web.document.documentElement?.setAttribute('style', 'background-color:$hex');
    web.document.body?.style.backgroundColor = hex;
  } catch (_) {}
}
