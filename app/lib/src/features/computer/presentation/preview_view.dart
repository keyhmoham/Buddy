import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/adaptive_sheet.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../domain/models/computer.dart';
import '../../desk/presentation/desk_controller.dart';
import '../../desk/presentation/web_page_view.dart';
import 'computer_monitor.dart';
import 'computer_view.dart';
import 'keep_awake.dart';
import 'preview_states.dart';
import 'space_computer.dart';

/// Opens a preview: as a card window on the desk on wide screens, in a
/// bottom sheet on phones. Either wakes the computer and starts the
/// preview's app when needed, then shows it.
Future<void> openPreview(
  BuildContext context, {
  required String spaceId,
  required String page,
  required String title,
}) async {
  final desk = DeskScope.maybeOf(context);
  if (desk != null &&
      MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    await desk.openPage(page, title: title);
    return;
  }
  if (MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    // Wide screen without a desk: a docked panel, never a bottom sheet.
    await showFloatingPanel(
      context,
      Builder(
        builder: (panel) => ColoredBox(
          color: const Color(0xFF1B1F25),
          child: LivePreview(
            spaceId: spaceId,
            page: page,
            title: title,
            embed: 'screen',
            onClose: () => Navigator.of(panel).pop(),
          ),
        ),
      ),
      maxWidth: 960,
    );
    return;
  }
  await showOpaqueAdaptiveSheet<void>(
    context,
    // Opaque bezel, not the frosted app-sheet chrome. The screen is touched,
    // so only the handle moves the sheet.
    color: const Color(0xFF1B1F25),
    body: Builder(
      builder: (sheet) => LivePreview(
        spaceId: spaceId,
        page: page,
        title: title,
        embed: 'screen',
        onClose: () => Navigator.of(sheet).pop(),
      ),
    ),
  );
}

enum _Phase { preparing, ready, unavailable, asleep }

/// A preview, made ready before it is shown: the computer is woken if it
/// sleeps and the preview's app started again if it is not answering
/// (spaces.proxy_open), with each step said as it happens; then the page,
/// live. While it is on screen the computer counts as in use; if it falls
/// asleep anyway, the page offers to wake it and reconnect.
class LivePreview extends ConsumerStatefulWidget {
  const LivePreview({
    super.key,
    required this.page,
    this.spaceId = '',
    this.title = '',
    this.embed = 'desk',
    this.onClose,
    this.content,
    this.compact = false,
    this.frameless = false,
  });

  /// The gateway path: `/v1/proxy/<id>/…`.
  final String page;

  /// The space whose computer serves it ('' when unknown: then its state is
  /// not followed).
  final String spaceId;
  final String title;

  /// Where it is shown (desk, screen, gadget).
  final String embed;

  /// In a sheet: a header names the page and closes it.
  final VoidCallback? onClose;

  /// What is shown once the service is up, instead of the web page (an
  /// Elpian app's native view).
  final WidgetBuilder? content;

  /// Shown as a phone-board widget: while it is not ready, a quiet tile
  /// state instead of the full explanations (a tap opens it in full).
  final bool compact;

  /// App gadgets: no web URL strip or other host chrome — the content
  /// draws its own shape. Desk apps keep their CardWindow frame instead.
  final bool frameless;

  @override
  ConsumerState<LivePreview> createState() => _LivePreviewState();
}

class _LivePreviewState extends ConsumerState<LivePreview> {
  _Phase _phase = _Phase.preparing;
  String _problem = '';
  String _log = '';
  int _generation = 0;
  late final _keepAwake = KeepAwake(() => ref.read(_provider.notifier).keepAwake());
  bool _wasAwake = false;

  late final _provider = spaceComputerProvider(widget.spaceId);

  /// Null while it is not known which space serves the page.
  SpaceComputer? get _computer => widget.spaceId.isEmpty ? null : ref.read(_provider);

  String get _name => widget.title.isEmpty ? context.l10n.thePage : widget.title;

  @override
  void initState() {
    super.initState();
    if (widget.spaceId.isNotEmpty) ref.listenManual(_provider, fireImmediately: true, (_, computer) => _follow(computer));
    unawaited(_prepare());
  }

  @override
  void dispose() {
    _keepAwake.on = false;
    super.dispose();
  }

  void _follow(SpaceComputer computer) {
    // It fell asleep under the page: say so instead of a broken page.
    if (_wasAwake && computer.state.off && _phase == _Phase.ready) {
      setState(() => _phase = _Phase.asleep);
      _keepAwake.on = false;
    }
    _wasAwake = computer.awake;
  }

  Future<void> _prepare() async {
    setState(() {
      _phase = _Phase.preparing;
      _problem = _log = '';
    });
    final id = proxyIdOf(widget.page);
    if (id == null) {
      _show();
      return;
    }
    try {
      final page = await ref.read(buddyServiceProvider).preparePreview(id);
      if (!mounted) return;
      if (!page.ready) {
        setState(() {
          _phase = _Phase.unavailable;
          _problem = page.canStart
              ? context.l10n.didNotStartOnTheComputer(_name)
              : context.l10n.nothingIsAnsweringForYetAsk(_name);
          _log = page.log;
        });
        return;
      }
      _show();
    } catch (e) {
      if (!mounted) return;
      // Someone who may only look (or an older node) cannot prepare it:
      // the page is shown as it is when the computer is awake.
      if (_computer?.awake ?? false) {
        _show();
        return;
      }
      setState(() {
        _phase = _Phase.unavailable;
        _problem = context.l10n.theComputerCouldNotBeWoken(_short(e));
      });
    }
  }

  void _show() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.ready;
      _generation++;
      _wasAwake = true;
    });
    if (_computer != null) _keepAwake.on = true;
  }

  static String _short(Object e) {
    final text = '$e';
    return text.length > 200 ? '${text.substring(0, 200)}…' : text;
  }

  Uri? get _browserUrl {
    try {
      return Uri.parse(ref.read(buddyServiceProvider).proxyUrl(widget.page));
    } catch (_) {
      return null;
    }
  }

  Future<void> _openInBrowser() async {
    final url = _browserUrl;
    if (url == null ||
        !await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) context.showMessage(context.l10n.couldNotOpenTheBrowser);
    }
  }

  @override
  Widget build(BuildContext context) {
    final computer = widget.spaceId.isEmpty ? null : ref.watch(_provider);
    if (widget.compact && _phase != _Phase.ready) {
      final scheme = Theme.of(context).colorScheme;
      return Center(
        child: _phase == _Phase.preparing
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              )
            : Icon(
                _phase == _Phase.asleep
                    ? AppIcons.moon
                    : AppIcons.cloudOff,
                color: scheme.onSurfaceVariant,
              ),
      );
    }
    final body = switch (_phase) {
      _Phase.ready when widget.content != null => KeyedSubtree(
        key: ValueKey('${widget.page}#$_generation'),
        child: widget.content!(context),
      ),
      _Phase.ready => WebPageView(
        key: ValueKey('${widget.page}#$_generation'),
        page: widget.page,
        embed: widget.embed,
        // Sheet header or a frameless App UI gadget replaces the strip.
        showStrip: widget.onClose == null && !widget.frameless,
        claimGestures: widget.onClose != null,
      ),
      _Phase.preparing => Preparing(
        step: computer?.awake ?? true
            ? context.l10n.starting2(_name)
            : context.l10n.wakingTheComputer,
        detail: computer?.awake ?? true
            ? context.l10n.makingSureItIsRunningAnd
            : context.l10n.itSleptWhileNothingUsedIt,
      ),
      _Phase.unavailable => Problem(
        icon: AppIcons.cloudOff,
        title: context.l10n.notAvailableRightNow,
        text: _problem,
        log: _log,
        primary: (appL10n.data('Try again'), _prepare),
        secondary: (appL10n.data('Show anyway'), _show),
      ),
      _Phase.asleep => Problem(
        icon: AppIcons.moon,
        title: context.l10n.theComputerFellAsleep,
        text: context.l10n.nothingWasUsingItSoIt,
        primary: (appL10n.data('Wake and reconnect'), _prepare),
      ),
    };
    if (widget.onClose == null) return body;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: context.surfaceColor(SurfaceRole.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 56,
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 16, end: 4)),
            decoration: BoxDecoration(
              color: context.surfaceColor(SurfaceRole.pane),
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant, width: .5),
              ),
            ),
            child: Row(
              children: [
                Icon(AppIcons.globe, size: context.iconSize(18), color: scheme.primary),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title.isEmpty ? context.l10n.preview : widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.text.body,
                          fontWeight: context.weight(700),
                        ),
                      ),
                      if (computer != null)
                        Row(
                          children: [
                            ComputerStateLight(computer.state, size: 6),
                            SizedBox(width: context.space(5)),
                            Text(
                              context.l10n.computer2(computer.state.label.toLowerCase()),
                              style: TextStyle(
                                fontSize: context.text.small,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.reload,
                  visualDensity: VisualDensity.compact,
                  onPressed: _prepare,
                  icon: Icon(AppIcons.refreshCw, size: context.iconSize(20)),
                ),
                IconButton(
                  tooltip: context.l10n.openInTheBrowser,
                  visualDensity: VisualDensity.compact,
                  onPressed: _openInBrowser,
                  icon: Icon(AppIcons.externalLink, size: context.iconSize(19)),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onClose,
                  icon: Icon(AppIcons.close, size: context.iconSize(21)),
                ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Copies a preview's address (without the sign-in it is opened with).
Future<void> copyPreviewLink(BuildContext context, String page) async {
  final url = Uri.parse(context.read(buddyServiceProvider).proxyUrl(page));
  final bare = url.replace(
    queryParameters: {
      for (final e in url.queryParameters.entries)
        if (e.key != 'token') e.key: e.value,
    },
  );
  await Clipboard.setData(
    ClipboardData(text: bare.toString().replaceFirst(RegExp(r'\?$'), '')),
  );
  if (context.mounted) context.showMessage(context.l10n.linkCopied);
}
