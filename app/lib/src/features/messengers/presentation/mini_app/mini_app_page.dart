import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/adaptive_sheet.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/widgets/page_parts.dart';
import 'mini_app_frame.dart';
import 'mini_app_state.dart';
import 'telegram_launch.dart';

/// Opens a Telegram mini app the way Telegram does: inside the app, in the web view (or the frame
/// of the web build), with the Web Apps bridge. [signedUrl] is the address Telegram signed for this
/// person and bot. Where no view exists (Linux desktop) it opens the browser, where the page runs
/// without the bridge.
///
/// A phone gets a full page; a wide screen gets a centred window like Telegram Desktop's.
Future<void> showMiniApp(
  BuildContext context, {
  required String title,
  required String signedUrl,
  bool full = true,
  Future<void> Function(Uri url)? openExternal,
}) async {
  Future<void> external(Uri u) async {
    if (openExternal != null) return openExternal(u);
    await launchUrl(u, mode: LaunchMode.externalApplication);
  }

  if (!miniAppFrameSupported) {
    await external(Uri.parse(signedUrl));
    return;
  }
  final size = MediaQuery.sizeOf(context);
  if (size.width >= 720) {
    // A wide screen gets a centred window like Telegram Desktop's.
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: context.insets(const EdgeInsets.all(24)),
        child: SizedBox(
          width: 440,
          height: size.height - 48 < 820 ? size.height - 48 : 820,
          child: MiniAppPage(title: title, signedUrl: signedUrl, openExternal: external),
        ),
      ),
    );
    return;
  }
  // A phone gets the app's bottom sheet: it opens tall (full screen when the bot asks), the handle
  // drags it to two thirds, up to full screen, or down to close. Only the handle drags: the page
  // inside is touched itself.
  await showAdaptiveSheet<void>(
    context,
    alwaysExpandable: true,
    initialExtent: full ? 1 : 0.94,
    dragFromContent: false,
    isDismissible: false,
    handle: const _MiniAppHandle(),
    surface: (c, radius, content) => CornerClip(
      corners: radius,
      child: Material(color: Theme.of(c).colorScheme.surface, child: content),
    ),
    body: MiniAppPage(title: title, signedUrl: signedUrl, openExternal: external, inSheet: true),
  );
}

class _MiniAppHandle extends StatelessWidget {
  const _MiniAppHandle();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 22,
    child: Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: ShapeDecoration(
          color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: .4),
          shape: context.style.shapeOf(context.corners(2)),
        ),
      ),
    ),
  );
}

typedef MiniAppFrameBuilder =
    Widget Function({
      Key? key,
      required String url,
      required void Function(String type, Object? data) onEvent,
      required void Function(void Function(String type, Object? data) send) onReady,
      required void Function({required bool loading, String? error}) onStatus,
      required Future<void> Function(Uri url) openExternal,
      required Color background,
    });

class MiniAppPage extends StatefulWidget {
  const MiniAppPage({
    super.key,
    required this.title,
    required this.signedUrl,
    required this.openExternal,
    this.inSheet = false,
    this.frameBuilder = miniAppFrame,
  });

  /// The view that runs the page; a test puts a stand-in here.
  final MiniAppFrameBuilder frameBuilder;

  /// Shown in the bottom sheet: the sheet already clears the status bar.
  final bool inSheet;
  final String title;
  final String signedUrl;
  final Future<void> Function(Uri url) openExternal;

  @override
  State<MiniAppPage> createState() => _MiniAppPageState();
}

class _MiniAppPageState extends State<MiniAppPage> implements MiniAppHost {
  late final MiniAppState _state;
  void Function(String, Object?)? _send;
  final List<(String, Object?)> _early = [];
  String? _url;
  int _generation = 0;
  bool _loading = true;
  String? _error;
  Brightness? _brightness;

  /// A page that is blocked from showing in a frame (X-Frame-Options, frame-ancestors) raises no
  /// error the app can see; it just never speaks. Silence for this long says so.
  Timer? _watchdog;
  bool _silent = false;

  @override
  void initState() {
    super.initState();
    _state = MiniAppState(host: this, send: _post, theme: () => telegramThemeParams(Theme.of(context)));
    _arm();
    _state.addListener(_changed);
  }

  @override
  void dispose() {
    _state.removeListener(_changed);
    _state.dispose();
    _watchdog?.cancel();
    unawaited(forgetMiniAppData(Uri.parse(widget.signedUrl)));
    super.dispose();
  }

  void _arm() {
    _watchdog?.cancel();
    _silent = false;
    _watchdog = Timer(const Duration(seconds: 12), () {
      if (mounted && !_heard) setState(() => _silent = true);
    });
  }

  bool _heard = false;
  bool _closed = false;

  void _changed() {
    if (mounted) setState(() {});
  }

  void _post(String type, Object? data) {
    final s = _send;
    if (s == null) {
      _early.add((type, data));
    } else {
      s(type, data);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _url ??= telegramLaunchUrl(widget.signedUrl, theme: telegramThemeParams(Theme.of(context)));
    final b = Theme.of(context).brightness;
    if (_brightness != null && _brightness != b) _state.themeChanged();
    _brightness = b;
  }

  @override
  void close() {
    // pop, not maybePop: this page's PopScope answers every maybePop by asking to close, which
    // would ask again, and again.
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  @override
  Future<void> openLink(Uri url) => widget.openExternal(url);

  @override
  Future<String?> showPopup(MiniAppPopup popup) {
    if (!mounted) return Future.value();
    final m = MaterialLocalizations.of(context);
    String label(MiniAppPopupButton b) => b.text.isNotEmpty
        ? b.text
        : switch (b.type) {
            'ok' => m.okButtonLabel,
            'cancel' => m.cancelButtonLabel,
            _ => context.l10n.close,
          };
    return showAppForm<String>(
      context,
      Builder(
        builder: (context) => Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: SheetTitle(popup.title.isEmpty ? widget.title : popup.title, text: popup.message),
                ),
              ),
              for (final (i, b) in popup.buttons.indexed) ...[
                if (i > 0) SizedBox(height: context.space(4)),
                WideButton(
                  label: label(b),
                  quiet: i > 0,
                  danger: b.type == 'destructive',
                  onPressed: () => Navigator.pop(context, b.id),
                ),
              ],
            ],
          ),
        ),
      ),
      maxWidth: 440,
    );
  }

  /// Back: the page's own back button when it shows one, else close (asking first when the page
  /// asked to confirm).
  Future<void> _onBack() async {
    if (_state.backVisible) {
      _state.pressBack();
      return;
    }
    await _askClose();
  }

  Future<void> _askClose() async {
    if (_state.closeConfirm) {
      final m = MaterialLocalizations.of(context);
      final ok = await askFirst(
        context,
        title: widget.title,
        text: context.l10n.youHaveUnsavedChanges,
        action: context.l10n.leave,
        cancel: m.cancelButtonLabel,
      );
      if (!ok) return;
    }
    close();
  }

  void _reload() {
    setState(() {
      _generation++;
      _loading = true;
      _error = null;
      _send = null;
      _heard = false;
      _state.ready = false;
      _arm();
    });
  }

  Color _headerColor(ColorScheme s) {
    final c = _state.headerColor;
    if (c != null) return c;
    return switch (_state.headerColorKey) {
      'secondary_bg_color' => s.surfaceContainerLow,
      _ => s.surface,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final header = _headerColor(scheme);
    final bg = _state.backgroundColor ?? scheme.surface;
    final onHeader = ThemeData.estimateBrightnessForColor(header) == Brightness.dark ? Colors.white : Colors.black87;
    final frame = LayoutBuilder(
      builder: (context, box) {
        final pad = MediaQuery.paddingOf(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _state.setViewport(box.maxHeight, EdgeInsets.only(bottom: pad.bottom));
        });
        return widget.frameBuilder(
          key: ValueKey(_generation),
          url: _url!,
          background: bg,
          onEvent: (t, d) {
            if (!_heard || _silent) {
              _heard = true;
              if (_silent && mounted) setState(() => _silent = false);
            }
            _state.onEvent(t, d);
          },
          onReady: (send) {
            _send = send;
            final early = List.of(_early);
            _early.clear();
            for (final (t, d) in early) {
              send(t, d);
            }
          },
          onStatus: ({required bool loading, String? error}) {
            if (!mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() {
                _loading = loading;
                if (error != null) _error = error;
              });
            });
          },
          openExternal: widget.openExternal,
        );
      },
    );
    final page = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_onBack());
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: _state.fullscreen
            ? null
            : AppBar(
                toolbarHeight: kToolbarHeight,
                backgroundColor: header,
                foregroundColor: onHeader,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                leading: IconButton(
                  tooltip: _state.backVisible
                      ? MaterialLocalizations.of(context).backButtonTooltip
                      : context.l10n.close,
                  icon: Icon(_state.backVisible ? AppIcons.chevronBack : AppIcons.close),
                  onPressed: () => unawaited(_onBack()),
                ),
                title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                actions: [
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      switch (v) {
                        case 'settings':
                          _state.pressSettings();
                        case 'reload':
                          _reload();
                        case 'browser':
                          unawaited(widget.openExternal(Uri.parse(widget.signedUrl)));
                      }
                    },
                    itemBuilder: (_) => [
                      if (_state.settingsVisible)
                        PopupMenuItem(
                          value: 'settings',
                          child: Text(MaterialLocalizations.of(context).moreButtonTooltip),
                        ),
                      PopupMenuItem(value: 'reload', child: Text(context.l10n.reload)),
                      PopupMenuItem(value: 'browser', child: Text(context.l10n.openInBrowser)),
                    ],
                  ),
                ],
                bottom: _loading
                    ? const PreferredSize(
                        preferredSize: Size.fromHeight(2),
                        child: LinearProgressIndicator(minHeight: 2),
                      )
                    : null,
              ),
        body: Column(
          children: [
            Expanded(
              child: _error != null && !_state.ready
                  ? _Failed(
                      message: _error!,
                      onRetry: _reload,
                      onBrowser: () => unawaited(widget.openExternal(Uri.parse(widget.signedUrl))),
                    )
                  : frame,
            ),
            if (_silent && !_heard)
              _Silent(onRetry: _reload, onBrowser: () => unawaited(widget.openExternal(Uri.parse(widget.signedUrl)))),
            _BottomButtons(state: _state, scheme: scheme),
          ],
        ),
      ),
    );
    return widget.inSheet ? MediaQuery.removePadding(context: context, removeTop: true, child: page) : page;
  }
}

class _Silent extends StatelessWidget {
  const _Silent({required this.onRetry, required this.onBrowser});
  final VoidCallback onRetry, onBrowser;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 8, 8)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.l10n.miniAppNotStarting,
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
          ),
          TextButton(onPressed: onBrowser, child: Text(context.l10n.openInBrowser)),
          TextButton(onPressed: onRetry, child: Text(context.l10n.retry)),
        ],
      ),
    ),
  );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry, required this.onBrowser});
  final String message;
  final VoidCallback onRetry, onBrowser;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: context.insets(const EdgeInsets.all(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          SizedBox(height: context.space(16)),
          FilledButton(onPressed: onRetry, child: Text(context.l10n.retry)),
          TextButton(onPressed: onBrowser, child: Text(context.l10n.openInBrowser)),
        ],
      ),
    ),
  );
}

/// The page's own main and secondary buttons.
class _BottomButtons extends StatelessWidget {
  const _BottomButtons({required this.state, required this.scheme});
  final MiniAppState state;
  final ColorScheme scheme;

  Widget _button(BuildContext context, MiniAppButton b, VoidCallback onTap, {required bool main}) {
    final bg = b.color ?? (main ? scheme.primary : scheme.surfaceContainerHighest);
    final fg = b.textColor ?? (main ? scheme.onPrimary : scheme.primary);
    return SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: b.active && !b.progress ? onTap : null,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.5),
          disabledForegroundColor: fg.withValues(alpha: 0.7),
          shape: context.style.shape(context.corner(12)),
        ),
        child: b.progress
            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            : Text(b.text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final main = state.main.visible ? _button(context, state.main, state.pressMain, main: true) : null;
    final second = state.secondary.visible
        ? _button(context, state.secondary, state.pressSecondary, main: false)
        : null;
    if (main == null && second == null) return const SizedBox.shrink();
    final Widget content;
    if (main != null && second != null) {
      final pos = state.secondary.position;
      final vertical = pos == 'top' || pos == 'bottom';
      final first = pos == 'top' || pos == 'left';
      final kids = first ? [second, main] : [main, second];
      content = vertical
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final k in kids)
                  Padding(
                    padding: context.insets(const EdgeInsets.only(bottom: 8)),
                    child: SizedBox(width: double.infinity, child: k),
                  ),
              ],
            )
          : Row(
              children: [
                for (final k in kids)
                  Expanded(
                    child: Padding(padding: context.insets(const EdgeInsets.symmetric(horizontal: 4)), child: k),
                  ),
              ],
            );
    } else {
      content = SizedBox(width: double.infinity, child: main ?? second);
    }
    return Material(
      color: state.bottomBarColor ?? scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 10)), child: content),
      ),
    );
  }
}
