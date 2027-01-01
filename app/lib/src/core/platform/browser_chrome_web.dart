import 'package:web/web.dart' as web;

/// Sets the page colour the browser reads for its bars: every `theme-color` tag (address bar) and the background of
/// the page itself (Chrome on Android takes the bottom bar of a tab from it). [argb] is 0xAARRGGBB; the page is opaque.
///
/// An installed app is different: its status bar follows the tag, but its system navigation bar can only take the
/// manifest's `theme_color`, which is fixed at install time. web/manifest.json has none, so that bar follows the phone.
///
/// Flutter's own engine writes a tag too (`#flutterweb-theme`, from the app's title colour) after every frame that
/// changes it, so no tag is taken out or added here: each one that exists is changed in place, and this runs after
/// the frame, so the page colour is what is left.
void paint(int argb) {
  final hex = '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  try {
    final head = web.document.head;
    if (head == null) return;
    var tags = web.document.querySelectorAll('meta[name="theme-color"]');
    if (tags.length == 0) {
      head.append(web.document.createElement('meta')..setAttribute('name', 'theme-color'));
      tags = web.document.querySelectorAll('meta[name="theme-color"]');
    }
    for (var i = 0; i < tags.length; i++) {
      (tags.item(i)! as web.Element)
        ..removeAttribute('media')
        ..setAttribute('content', hex);
    }
    // `--page` is the colour of the splash, which is still fading out over the first frame.
    web.document.documentElement?.setAttribute('style', 'background-color:$hex;--page:$hex');
    web.document.body?.style.backgroundColor = hex;
    // The splash of the next visit starts in this colour (web/index.html).
    web.window.localStorage.setItem('tooti.page', hex);
  } catch (_) {}
}
