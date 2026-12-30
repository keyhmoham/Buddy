import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/services/remote_browser.dart';
import '../../../../data/services/remote_link.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_login.dart';

/// The node's sign-in browser as a live window: the person signs in on the network's own page,
/// shown as a picture that each new frame replaces; a click, a scroll or a key goes to the
/// node, which presses it in its Chromium. The node reads the cookies itself, so no cookie,
/// token or password passes through this app.
///
/// This is how the web build signs in (a page cannot read another site's cookies), and the
/// fallback on a phone for a network whose sign-in refuses an app's own web view (Google).
///
/// NOT TESTED against a live node: the protocol parts (`remote_browser.dart`) are unit tested;
/// the drawing and input handling were written without a node or a phone to try them on.
class RemoteWindow extends StatefulWidget {
  const RemoteWindow({
    super.key,
    required this.open,
    required this.networkName,
    required this.onDone,
    required this.onCancel,
    this.onPaste,
    this.connect,
    this.probe,
  });

  /// Asks the node for a browser of this size (`MessengerApi.browserStart`, or a local handoff).
  final Future<BrowserSession> Function(int width, int height) open;
  final String networkName;

  /// The node's browser has signed in: the session to hand to the step (or to take values from).
  final void Function(BrowserSession session) onDone;
  final VoidCallback onCancel;
  final VoidCallback? onPaste;

  /// Replaces the socket (tests).
  final RemoteLink Function(Uri uri)? connect;

  /// Replaces the plain HTTP request that tells a blocked WebSocket from an unreachable node (tests): the answer's status and start of body.
  final Future<String> Function(Uri uri)? probe;

  @override
  State<RemoteWindow> createState() => _RemoteWindowState();
}

class _RemoteWindowState extends State<RemoteWindow> {
  RemoteLink? _channel;
  StreamSubscription<Object?>? _sub;
  BrowserSession? _session;
  BrowserStatus? _status;
  Uint8List? _frame;
  String? _error;

  /// What went wrong at the wire, for the person who runs the server (shown under the status; not translated).
  String? _detail;
  Timer? _noPicture;
  bool _finished = false;
  bool _closed = false;
  int _w = 1000;
  int _h = 720;
  double _boxW = 1;
  final _typing = TextEditingController();
  final _typingFocus = FocusNode();

  // A touch: a tap is a click and a drag is a scroll; a mouse sends its own events.
  Offset? _touchStart;
  Offset _touchLast = Offset.zero;
  bool _opened = false;

  @override
  void dispose() {
    _closed = true;
    _noPicture?.cancel();
    unawaited(_sub?.cancel());
    unawaited(_channel?.sink.close());
    _typing.dispose();
    _typingFocus.dispose();
    super.dispose();
  }

  Future<void> _start(double width) async {
    if (_opened) return;
    _opened = true;
    try {
      final size = windowSize(width);
      final session = await widget.open(size.w, size.h);
      if (_closed) return;
      _session = session;
      _w = session.status.width > 0 ? session.status.width : size.w;
      _h = session.status.height > 0 ? session.status.height : size.h;
      setState(() => _status = session.status);
      final uri = Uri.parse(session.url);
      final ch = widget.connect?.call(uri) ?? openRemoteLink(uri);
      _channel = ch;
      _sub = ch.stream.listen(
        _onData,
        onError: (Object e) => _lost(why: errorText(e)),
        onDone: _lost,
      );
      // A socket the proxy or the node refuses (a wrong Origin, no WebSocket upgrade through a proxy) fails here, not on the stream.
      unawaited(
        ch.ready.then<void>(
          (_) {},
          onError: (Object e) {
            _lost(
              why:
                  'The window could not be opened: $e. A proxy in front of the node must pass WebSocket upgrades, and the page\'s Origin must be the node\'s own host.',
            );
          },
        ),
      );
      // The browser started but nothing is drawn: say so instead of a spinner for ever.
      _noPicture = Timer(const Duration(seconds: 20), () {
        if (_closed || _frame != null || _finished || _status?.state == 'failed') {
          return; // a closed window has said why already
        }
        setState(
          () => _detail =
              'Connected, but the node has sent no picture for 20 s. Its browser may be slow to start or have stopped: see the node\'s log.',
        );
      });
    } on GatewayException catch (e) {
      if (!_closed) setState(() => _error = e.message);
    } catch (_) {
      if (!_closed) setState(() => _error = appL10n.remoteCouldNotOpen);
    }
  }

  bool _probed = false;

  /// A WebSocket that fails says nothing about why. The same address asked over plain HTTP (with a ticket that cannot be good, so
  /// nothing is used up) shows whether the node is reached at all: its own refusal in JSON means the route works and only the
  /// WebSocket upgrade is stopped (a proxy, a CDN, a VPN or the Origin check); anything else means the request never reached the node.
  Future<void> _explain() async {
    if (_probed || _frame != null) return;
    _probed = true;
    final session = _session;
    if (session == null) return;
    final ws = Uri.parse(session.url);
    final uri = ws.replace(scheme: ws.scheme == 'wss' ? 'https' : 'http', queryParameters: {'ticket': 'probe'});
    String answer;
    try {
      answer = await (widget.probe ?? askPlainly)(uri).timeout(const Duration(seconds: 10));
    } catch (e) {
      answer = 'no answer ($e)';
    }
    if (_closed) return;
    final reached = answer.contains('sign-in window') || answer.contains('"code"');
    final verdict = reached
        ? 'The node answers plain HTTP at this address, so only the WebSocket is stopped: a proxy, CDN or VPN that does not pass WebSocket upgrades, or the node refusing the page\'s Origin (its log says which).'
        : 'Not the node\'s own JSON answer: a CDN or firewall in front of the node often swaps a 403 for its own page, and often drops WebSockets too. If the server runs Tooti\'s docker compose, set DECILLION_WS_URL to the node\'s own address so this window skips it; otherwise turn WebSockets on in the CDN.';
    setState(() => _detail = '${_detail ?? ''}\n$verdict\nPlain HTTP answered: $answer');
  }

  void _lost({String? why}) {
    if (_closed || _finished) return;
    final s = _status;
    if (s != null && (s.state == 'failed' || s.state == 'done')) return;
    final code = _channel?.closeCode;
    final reason = _channel?.closeReason;
    final detail =
        why ??
        (code != null
            ? 'Closed by the other side ($code${reason != null && reason.isNotEmpty ? ': $reason' : ''}).'
            : null);
    setState(() => _detail = _frame == null ? (detail ?? 'The connection closed before any picture arrived.') : detail);
    if (_frame == null) unawaited(_explain());
    setState(
      () => _status = BrowserStatus(state: 'failed', reason: appL10n.remoteConnectionLost, width: _w, height: _h),
    );
  }

  void _onData(Object? data) {
    if (_closed) return;
    if (data is List<int>) {
      _noPicture?.cancel();
      setState(() {
        _frame = data is Uint8List ? data : Uint8List.fromList(data);
        _detail = null;
      });
      return;
    }
    if (data is! String) return;
    final st = readStatus(data);
    if (st == null) return;
    setState(() {
      _status = st;
      if (st.width > 0) _w = st.width;
      if (st.height > 0) _h = st.height;
    });
    if (st.state == 'done' && !_finished) {
      _finished = true;
      widget.onDone(_session!);
    }
  }

  void _send(String message) => _channel?.sink.add(message);

  ({double x, double y}) _at(Offset local, double boxH) =>
      toRemote(local.dx, local.dy, width: _boxW, height: boxH, remoteW: _w, remoteH: _h);

  int _mods() {
    final k = HardwareKeyboard.instance;
    return modifiers(alt: k.isAltPressed, ctrl: k.isControlPressed, meta: k.isMetaPressed, shift: k.isShiftPressed);
  }

  void _down(PointerDownEvent e, double boxH) {
    _typingFocus.requestFocus(); // a phone's keyboard opens on a tap
    if (e.kind == PointerDeviceKind.touch) {
      _touchStart = e.localPosition;
      _touchLast = e.localPosition;
      return;
    }
    final p = _at(e.localPosition, boxH);
    _send(mouseMessage('move', p));
    _send(mouseMessage('down', p, button: e.buttons & kSecondaryButton != 0 ? 'right' : 'left', mods: _mods()));
  }

  void _move(PointerMoveEvent e, double boxH) {
    if (e.kind == PointerDeviceKind.touch) {
      final d = e.localPosition - _touchLast;
      _touchLast = e.localPosition;
      // A drag scrolls the page as it moves.
      final start = _touchStart;
      if (start != null && (e.localPosition - start).distance > 8) {
        _send(wheelMessage(_at(e.localPosition, boxH), -d.dx * _w / _boxW, -d.dy * _h / boxH));
      }
      return;
    }
    _send(mouseMessage('move', _at(e.localPosition, boxH), mods: _mods()));
  }

  void _up(PointerUpEvent e, double boxH) {
    final p = _at(e.localPosition, boxH);
    if (e.kind == PointerDeviceKind.touch) {
      final start = _touchStart;
      _touchStart = null;
      if (start != null && (e.localPosition - start).distance <= 8) {
        _send(mouseMessage('move', p));
        _send(mouseMessage('down', p));
        _send(mouseMessage('up', p));
      }
      return;
    }
    _send(mouseMessage('up', p, mods: _mods()));
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    final name = _named(e.logicalKey);
    if (name == null) return KeyEventResult.ignored; // text goes through the field (an IME needs it)
    if (e is KeyUpEvent) {
      _send(keyMessage('up', name, vk: keyCodes[name] ?? 0, mods: _mods()));
    } else {
      _send(keyMessage('down', name, vk: keyCodes[name] ?? 0, mods: _mods()));
    }
    return KeyEventResult.handled;
  }

  String? _named(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) return 'Enter';
    if (k == LogicalKeyboardKey.backspace) return 'Backspace';
    if (k == LogicalKeyboardKey.tab) return 'Tab';
    if (k == LogicalKeyboardKey.escape) return 'Escape';
    if (k == LogicalKeyboardKey.arrowLeft) return 'ArrowLeft';
    if (k == LogicalKeyboardKey.arrowRight) return 'ArrowRight';
    if (k == LogicalKeyboardKey.arrowUp) return 'ArrowUp';
    if (k == LogicalKeyboardKey.arrowDown) return 'ArrowDown';
    if (k == LogicalKeyboardKey.delete) return 'Delete';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final over = _status?.state == 'failed' || _status?.state == 'closed';
    return LayoutBuilder(
      builder: (context, c) {
        _boxW = c.maxWidth.isFinite ? c.maxWidth : 360;
        if (!_opened) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_start(_boxW)));
        final boxH = _boxW * _h / _w;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _status != null && _status!.host.isNotEmpty
                  ? '🔒 ${_status!.host}'
                  : context.l10n.signInTo(widget.networkName),
              style: text.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: context.space(8)),
            CornerClip(
              corners: context.corners(12),
              child: SizedBox(
                width: _boxW,
                height: boxH,
                child: Listener(
                  key: const ValueKey('remote-window'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _down(e, boxH),
                  onPointerMove: (e) => _move(e, boxH),
                  onPointerUp: (e) => _up(e, boxH),
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) {
                      _send(
                        wheelMessage(_at(e.localPosition, boxH), e.scrollDelta.dx, e.scrollDelta.dy, mods: _mods()),
                      );
                    }
                  },
                  child: ColoredBox(
                    color: context.surfaceColor(SurfaceRole.inset),
                    child: _frame == null
                        ? const Center(child: CircularProgressIndicator())
                        : Image.memory(
                            _frame!,
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.low,
                          ),
                  ),
                ),
              ),
            ),
            SizedBox(height: context.space(8)),
            Focus(
              onKeyEvent: _key,
              child: TextField(
                key: const ValueKey('remote-typing'),
                controller: _typing,
                focusNode: _typingFocus,
                enabled: !over && _error == null,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: context.l10n.remoteTypeHint,
                  fillColor: AppTextField.fillOf(context),
                ),
                onChanged: (t) {
                  if (t.isNotEmpty) _send(textMessage(t));
                  _typing.clear();
                },
              ),
            ),
            SizedBox(height: context.space(8)),
            Text(
              _error ?? statusLine(_status, widget.networkName),
              style: text.bodySmall?.copyWith(color: _error != null ? scheme.error : scheme.onSurfaceVariant),
            ),
            if (_detail != null)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 4)),
                child: SelectableText(
                  _detail!,
                  key: const ValueKey('remote-detail'),
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            SizedBox(height: context.space(8)),
            Wrap(
              spacing: context.space(8),
              runSpacing: context.space(8),
              children: [
                if (!over && _error == null)
                  OutlinedButton(
                    key: const ValueKey('remote-force'),
                    onPressed: () => _send(forceMessage),
                    child: Text(context.l10n.imSignedIn),
                  ),
                if (widget.onPaste != null)
                  TextButton(
                    key: const ValueKey('remote-paste'),
                    onPressed: widget.onPaste,
                    child: Text(context.l10n.pasteInstead),
                  ),
                TextButton(onPressed: widget.onCancel, child: Text(context.l10n.cancel)),
              ],
            ),
          ],
        );
      },
    );
  }
}
