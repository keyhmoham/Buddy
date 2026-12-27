import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A button a mini app draws at the bottom (`web_app_setup_main_button` / `…secondary_button`).
@immutable
class MiniAppButton {
  const MiniAppButton({
    this.visible = false,
    this.active = true,
    this.text = '',
    this.color,
    this.textColor,
    this.progress = false,
    this.position = 'left',
  });
  final bool visible, active, progress;
  final String text;
  final Color? color, textColor;

  /// Secondary button only: left, right, top or bottom, against the main button.
  final String position;

  static Color? _color(Object? v) {
    if (v is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)) return null;
    return Color(0xFF000000 | int.parse(v.substring(1), radix: 16));
  }

  factory MiniAppButton.fromEvent(Object? d) {
    final j = d is Map<dynamic, dynamic> ? d : const <dynamic, dynamic>{};
    return MiniAppButton(
      visible: j['is_visible'] == true,
      active: j['is_active'] != false,
      text: '${j['text'] ?? ''}'.trim(),
      color: _color(j['color']),
      textColor: _color(j['text_color']),
      progress: j['is_progress_visible'] == true,
      position: '${j['position'] ?? 'left'}',
    );
  }
}

/// One choice of a popup (`web_app_open_popup`).
@immutable
class MiniAppPopupButton {
  const MiniAppPopupButton({required this.id, required this.type, this.text = ''});
  final String id, type, text;
}

@immutable
class MiniAppPopup {
  const MiniAppPopup({this.title = '', required this.message, required this.buttons});
  final String title, message;
  final List<MiniAppPopupButton> buttons;
}

/// What the page behind a mini app asks the app to do that needs the screen.
abstract interface class MiniAppHost {
  /// Closes the mini app.
  void close();

  /// `web_app_open_link`: a normal address, not inside the mini app.
  Future<void> openLink(Uri url);

  /// Shows a popup and answers with the id of the button chosen, or null when it is dismissed.
  Future<String?> showPopup(MiniAppPopup popup);
}

/// Everything the Telegram Web Apps bridge keeps for one open mini app, and what it does with the
/// events the page sends (https://core.telegram.org/api/web-events). It knows nothing of how the
/// events travel: [send] puts one to the page.
///
/// Built: ready/expand/close, main + secondary + back + settings buttons, closing confirmation,
/// header/background/bottom colours, popups, haptics, links, theme and viewport requests,
/// clipboard read, fullscreen. Answered "not available" (so the page falls back instead of
/// waiting): invoices, QR scanner, contact/phone/write access, location, sensors, biometrics,
/// storage and the other things that need the network's own account.
class MiniAppState extends ChangeNotifier {
  MiniAppState({required this.host, required this.send, required Map<String, String> Function() theme})
    : _theme = theme;

  final MiniAppHost host;
  final void Function(String type, Object? data) send;
  final Map<String, String> Function() _theme;

  bool ready = false;
  bool backVisible = false;
  bool settingsVisible = false;
  bool closeConfirm = false;
  bool fullscreen = false;
  MiniAppButton main = const MiniAppButton();
  MiniAppButton secondary = const MiniAppButton();
  Color? headerColor, backgroundColor, bottomBarColor;
  String? headerColorKey;

  double viewportHeight = 0;
  EdgeInsets safeArea = EdgeInsets.zero;

  /// An event from the page.
  void onEvent(String type, Object? data) {
    final d = data is Map<dynamic, dynamic> ? data : const <dynamic, dynamic>{};
    switch (type) {
      case 'web_app_ready':
        ready = true;
      case 'web_app_expand' ||
          'web_app_hide_keyboard' ||
          'web_app_setup_swipe_behavior' ||
          'iframe_ready' ||
          'iframe_will_reload':
        break;
      case 'web_app_close':
        host.close();
        return;
      case 'web_app_setup_main_button':
        main = MiniAppButton.fromEvent(d);
      case 'web_app_setup_secondary_button':
        secondary = MiniAppButton.fromEvent(d);
      case 'web_app_setup_back_button':
        backVisible = d['is_visible'] == true;
      case 'web_app_setup_settings_button':
        settingsVisible = d['is_visible'] == true;
      case 'web_app_setup_closing_behavior':
        closeConfirm = d['need_confirmation'] == true;
      case 'web_app_set_header_color':
        headerColor = MiniAppButton._color(d['color']);
        headerColorKey = '${d['color_key'] ?? ''}';
      case 'web_app_set_background_color':
        backgroundColor = MiniAppButton._color(d['color']);
      case 'web_app_set_bottom_bar_color':
        bottomBarColor = MiniAppButton._color(d['color']);
      case 'web_app_request_theme':
        send('theme_changed', {'theme_params': _theme()});
        return;
      case 'web_app_request_viewport':
        sendViewport(stable: true);
        return;
      case 'web_app_request_safe_area':
        send('safe_area_changed', _insets(safeArea));
        return;
      case 'web_app_request_content_safe_area':
        send('content_safe_area_changed', _insets(EdgeInsets.zero));
        return;
      case 'web_app_request_fullscreen':
        fullscreen = true;
        send('fullscreen_changed', {'is_fullscreen': true});
      case 'web_app_exit_fullscreen':
        fullscreen = false;
        send('fullscreen_changed', {'is_fullscreen': false});
      case 'web_app_trigger_haptic_feedback':
        unawaited(_haptic(d));
        return;
      case 'web_app_open_link':
        final u = Uri.tryParse('${d['url'] ?? ''}');
        if (u != null && (u.scheme == 'https' || u.scheme == 'http')) unawaited(host.openLink(u));
        return;
      case 'web_app_open_tg_link':
        // A link to something inside Telegram: its public address does the same in a browser.
        final path = '${d['path_full'] ?? ''}'.replaceFirst(RegExp(r'^/+'), '');
        if (path.isNotEmpty) unawaited(host.openLink(Uri.parse('https://t.me/$path')));
        return;
      case 'web_app_open_popup':
        unawaited(_popup(d));
        return;
      case 'web_app_read_text_from_clipboard':
        unawaited(_clipboard(d));
        return;
      case 'web_app_data_send':
        // Only a keyboard-button mini app sends data, and the answer goes to the bot as a service
        // message; there is no such send here, so it just closes like the official app does.
        host.close();
        return;
      case 'web_app_request_write_access':
        send('write_access_requested', {'status': 'cancelled'});
        return;
      case 'web_app_request_phone':
        send('phone_requested', {'status': 'cancelled'});
        return;
      case 'web_app_open_invoice':
        send('invoice_closed', {'slug': '${d['slug'] ?? ''}', 'status': 'failed'});
        return;
      case 'web_app_open_scan_qr_popup':
        send('scan_qr_popup_closed', const {});
        return;
      case 'web_app_invoke_custom_method':
        send('custom_method_invoked', {'req_id': d['req_id'], 'error': 'METHOD_INVALID'});
        return;
      case 'web_app_check_location' || 'web_app_request_location':
        send('location_checked', {'available': false});
        return;
      case 'web_app_biometry_get_info':
        send('biometry_info_received', {'available': false});
        return;
      case 'web_app_check_home_screen':
        send('home_screen_checked', {'status': 'unsupported'});
        return;
      case 'web_app_add_to_home_screen':
        send('home_screen_failed', {'error': 'UNSUPPORTED'});
        return;
      case 'web_app_device_storage_save_key' || 'web_app_device_storage_get_key' || 'web_app_device_storage_clear':
        send('device_storage_failed', {'req_id': d['req_id'], 'error': 'UNSUPPORTED'});
        return;
      case 'web_app_secure_storage_save_key' ||
          'web_app_secure_storage_get_key' ||
          'web_app_secure_storage_restore_key' ||
          'web_app_secure_storage_clear':
        send('secure_storage_failed', {'req_id': d['req_id'], 'error': 'UNSUPPORTED'});
        return;
      case 'web_app_start_accelerometer':
        send('accelerometer_failed', {'error': 'UNSUPPORTED'});
        return;
      case 'web_app_start_gyroscope':
        send('gyroscope_failed', {'error': 'UNSUPPORTED'});
        return;
      case 'web_app_start_device_orientation':
        send('device_orientation_failed', {'error': 'UNSUPPORTED'});
        return;
      default:
        return;
    }
    notifyListeners();
  }

  Map<String, Object?> _insets(EdgeInsets i) => {'top': i.top, 'bottom': i.bottom, 'left': i.left, 'right': i.right};

  /// The page is told how tall the area is (a mini app lays itself out to it).
  void sendViewport({required bool stable}) {
    send('viewport_changed', {'height': viewportHeight, 'is_state_stable': stable, 'is_expanded': true});
  }

  void setViewport(double height, EdgeInsets inset) {
    final changed = (height - viewportHeight).abs() > 0.5;
    final insetChanged = inset != safeArea;
    viewportHeight = height;
    safeArea = inset;
    if (!ready) return;
    if (changed) sendViewport(stable: true);
    if (insetChanged) send('safe_area_changed', _insets(inset));
  }

  void pressMain() {
    if (!main.visible || !main.active || main.progress) return;
    send('main_button_pressed', null);
  }

  void pressSecondary() {
    if (!secondary.visible || !secondary.active || secondary.progress) return;
    send('secondary_button_pressed', null);
  }

  void pressBack() => send('back_button_pressed', null);
  void pressSettings() => send('settings_button_pressed', null);

  void themeChanged() => send('theme_changed', {'theme_params': _theme()});

  Future<void> _haptic(Map<dynamic, dynamic> d) async {
    switch ('${d['type']}') {
      case 'impact':
        await switch ('${d['impact_style']}') {
          'light' || 'soft' => HapticFeedback.lightImpact(),
          'heavy' || 'rigid' => HapticFeedback.heavyImpact(),
          _ => HapticFeedback.mediumImpact(),
        };
      case 'notification':
        await (('${d['notification_type']}' == 'error') ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact());
      default:
        await HapticFeedback.selectionClick();
    }
  }

  Future<void> _popup(Map<dynamic, dynamic> d) async {
    final raw = d['buttons'];
    final buttons = [
      if (raw is List)
        for (final b in raw)
          if (b is Map)
            MiniAppPopupButton(id: '${b['id'] ?? ''}', type: '${b['type'] ?? 'default'}', text: '${b['text'] ?? ''}'),
    ];
    final id = await host.showPopup(
      MiniAppPopup(
        title: '${d['title'] ?? ''}',
        message: '${d['message'] ?? ''}',
        buttons: buttons.isEmpty ? const [MiniAppPopupButton(id: '', type: 'close')] : buttons,
      ),
    );
    send('popup_closed', id == null ? const {} : {'button_id': id});
  }

  Future<void> _clipboard(Map<dynamic, dynamic> d) async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {}
    send('clipboard_text_received', {'req_id': d['req_id'], 'data': text});
  }
}
