import 'dart:convert';

import '../../core/brand/brand.dart';
import '../../core/l10n/l10n.dart';
import '../../domain/models/messenger_login.dart';

/// The wire side of the node's sign-in browser (see `RemoteWindow`): where to connect, how big
/// to ask the page to be, and the messages both ways. Pure, so it is tested without a socket.
/// A web page cannot read another site's cookies, so the web build signs in in a browser the
/// node runs; the node reads the cookies itself and the app only learns that it is done.

/// `ws(s)://host/path?ticket=…` for a node reached at [base] (http(s) or a bare origin).
String windowUrl(String base, String path, String ticket) {
  final root = base.replaceFirst(RegExp(r'/+$'), '').replaceFirst(RegExp(r'^http', caseSensitive: false), 'ws');
  return '$root$path?ticket=${Uri.encodeQueryComponent(ticket)}';
}

/// The size the remote page is made at: the width the window has (the node clamps it to
/// 320–1600 × 400–1200), at a laptop's proportions unless a height is given.
({int w, int h}) windowSize(double availableWidth, [double availableHeight = 0]) {
  final w = availableWidth.round().clamp(320, 1280);
  final h = (availableHeight > 0 ? availableHeight : w * 0.72).round().clamp(400, 1000);
  return (w: w, h: h);
}

/// A pointer position on the shown picture → the position on the remote page (the picture is
/// scaled to fit the window).
({double x, double y}) toRemote(
  double dx,
  double dy, {
  required double width,
  required double height,
  required int remoteW,
  required int remoteH,
}) {
  if (width <= 0 || height <= 0) return (x: 0, y: 0);
  final x = dx / width * remoteW;
  final y = dy / height * remoteH;
  return (x: x.clamp(0, remoteW).toDouble(), y: y.clamp(0, remoteH).toDouble());
}

/// The DevTools modifier bitmask: Alt 1, Ctrl 2, Meta 4, Shift 8.
int modifiers({bool alt = false, bool ctrl = false, bool meta = false, bool shift = false}) =>
    (alt ? 1 : 0) | (ctrl ? 2 : 0) | (meta ? 4 : 0) | (shift ? 8 : 0);

String mouseMessage(String type, ({double x, double y}) at, {String button = 'left', int clicks = 1, int mods = 0}) =>
    jsonEncode({'t': 'mouse', 'type': type, 'x': at.x, 'y': at.y, 'button': button, 'clicks': clicks, 'mods': mods});

String wheelMessage(({double x, double y}) at, double dx, double dy, {int mods = 0}) =>
    jsonEncode({'t': 'mouse', 'type': 'wheel', 'x': at.x, 'y': at.y, 'dx': dx, 'dy': dy, 'mods': mods});

String textMessage(String text) =>
    jsonEncode({'t': 'text', 'text': text.length > 2000 ? text.substring(0, 2000) : text});

const forceMessage = '{"t":"force"}';

/// A key that is not text (Enter, Backspace, Tab, Escape, arrows): the node presses it.
String keyMessage(String type, String key, {String? code, int vk = 0, int mods = 0}) => jsonEncode({
  't': 'key',
  'type': type,
  'key': key,
  'code': code ?? key,
  if (key == 'Enter' && type == 'down') 'text': '\r',
  'vk': vk,
  'mods': mods,
});

/// Windows virtual-key codes for the keys the window sends as keys.
const keyCodes = {
  'Enter': 13,
  'Backspace': 8,
  'Tab': 9,
  'Escape': 27,
  'ArrowLeft': 37,
  'ArrowUp': 38,
  'ArrowRight': 39,
  'ArrowDown': 40,
  'Delete': 46,
};

/// What the node says as text: a status. Anything else is ignored (a frame is binary).
BrowserStatus? readStatus(String text) {
  try {
    final o = jsonDecode(text);
    if (o is Map && o['t'] == 'status' && o['status'] is Map && (o['status'] as Map)['state'] is String) {
      return BrowserStatus.fromJson((o['status'] as Map).cast());
    }
  } catch (_) {
    // not ours
  }
  return null;
}

/// The sentence under the window for what the node reports.
String statusLine(BrowserStatus? s, String networkName) {
  if (s == null || s.state == 'starting') return appL10n.remoteOpening(networkName);
  if (s.state == 'failed') return s.reason.isNotEmpty ? s.reason : appL10n.remoteStopped;
  if (s.state == 'done') return appL10n.remoteSignedIn;
  if (s.notice.isNotEmpty) return s.notice;
  return appL10n.remoteDefaultNote(networkName, Brand.shown);
}
