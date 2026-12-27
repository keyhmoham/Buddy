import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/app_settings.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/glass_surface.dart';
import 'web/web_page_frame.dart';
import '../../../data/providers.dart';

/// The app's theme as desk App UIs take it: brightness, accent seed, Material
/// color-scheme roles, and where the page is shown. Passed on the preview URL
/// (`decillion_theme`, `decillion_accent`, `decillion_scheme`) and live via
/// `decillion:theme` / `__decillionSetTheme` when Settings change.
Map<String, dynamic> webPageTheme(
  ThemeData theme, {
  String embed = 'desk',
  Color? accent,
}) {
  String hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  final s = theme.colorScheme;
  return {
    'mode': theme.brightness == Brightness.dark ? 'dark' : 'light',
    'embed': embed,
    'accent': hex(accent ?? s.primary),
    'scheme': {
      'primary': hex(s.primary),
      'onPrimary': hex(s.onPrimary),
      'primaryContainer': hex(s.primaryContainer),
      'onPrimaryContainer': hex(s.onPrimaryContainer),
      'secondary': hex(s.secondary),
      'onSecondary': hex(s.onSecondary),
      'secondaryContainer': hex(s.secondaryContainer),
      'onSecondaryContainer': hex(s.onSecondaryContainer),
      'tertiary': hex(s.tertiary),
      'onTertiary': hex(s.onTertiary),
      'tertiaryContainer': hex(s.tertiaryContainer),
      'onTertiaryContainer': hex(s.onTertiaryContainer),
      'error': hex(s.error),
      'onError': hex(s.onError),
      'errorContainer': hex(s.errorContainer),
      'onErrorContainer': hex(s.onErrorContainer),
      'surface': hex(s.surface),
      'onSurface': hex(s.onSurface),
      'onSurfaceVariant': hex(s.onSurfaceVariant),
      'surfaceContainerLowest': hex(s.surfaceContainerLowest),
      'surfaceContainerLow': hex(s.surfaceContainerLow),
      'surfaceContainer': hex(s.surfaceContainer),
      'surfaceContainerHigh': hex(s.surfaceContainerHigh),
      'surfaceContainerHighest': hex(s.surfaceContainerHighest),
      'outline': hex(s.outline),
      'outlineVariant': hex(s.outlineVariant),
      'inverseSurface': hex(s.inverseSurface),
      'onInverseSurface': hex(s.onInverseSurface),
      'inversePrimary': hex(s.inversePrimary),
      'background': hex(theme.scaffoldBackgroundColor),
    },
  };
}

/// The address of [page] (a preview gateway path) as the frame loads it:
/// signed in, with the app's theme for the kit to start in.
String webPageUrl(
  BuddyService service,
  String page,
  Map<String, dynamic> theme,
) {
  final base = Uri.parse(service.proxyUrl(page));
  final scheme = base64Url
      .encode(utf8.encode(jsonEncode(theme['scheme'])))
      .replaceAll('=', '');
  return base
      .replace(
        queryParameters: {
          ...base.queryParameters,
          'decillion_theme': '${theme['mode']}',
          'decillion_embed': '${theme['embed']}',
          'decillion_accent': '${theme['accent']}',
          'decillion_scheme': scheme,
        },
      )
      .toString();
}

/// A web page served from the space's sandbox (an agent's interactive
/// frontend for a tool, a site it built) inside the app: in a desk card
/// window, or full screen. It follows the app's theme live; a slim strip
/// says where it is and reloads it or opens it in the browser.
class WebPageView extends ConsumerStatefulWidget {
  const WebPageView({
    super.key,
    required this.page,
    this.embed = 'desk',
    this.showStrip = true,
    this.interactive = true,
    this.claimGestures = false,
  });

  /// The gateway path: /v1/proxy/<id>/….
  final String page;

  /// Where it is shown (desk, screen): pages may adapt their padding.
  final String embed;
  final bool showStrip;

  /// False: the page is only looked at (a live preview); taps reach the
  /// widgets around it.
  final bool interactive;

  /// Every touch on the page is its own (a remote screen inside a sheet).
  final bool claimGestures;

  @override
  ConsumerState<WebPageView> createState() => _WebPageViewState();
}

class _WebPageViewState extends ConsumerState<WebPageView> {
  WebPageHandle? _handle;
  bool _loading = true;
  String? _error;
  String? _url;
  Map<String, dynamic>? _theme;
  String _themeKey = '';
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = webPageTheme(
      Theme.of(context),
      embed: widget.embed,
      accent: AppSettingsScope.maybeOf(context)?.accent,
    );
    final key = jsonEncode(theme);
    if (key == _themeKey) return;
    _themeKey = key;
    _theme = theme;
    if (_url == null) {
      try {
        _url = webPageUrl(ref.read(buddyServiceProvider), widget.page, theme);
      } catch (_) {
        _error = context.l10n.thisIsNotAPageOf;
      }
    } else {
      // The page keeps its place; only its colors change.
      _handle?.setTheme(theme);
    }
  }

  void _status({bool loading = false, String? error}) {
    if (!mounted) return;
    setState(() {
      _loading = loading;
      _error = error;
    });
  }

  Future<void> _openExternal([Uri? url]) async {
    final target = url ?? Uri.parse(_url ?? '');
    try {
      if (await launchUrl(target, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotOpenTheBrowser)),
      );
    }
  }

  void _reload() {
    setState(() {
      _error = null;
      _loading = true;
    });
    if (_handle == null) {
      setState(() => _generation++);
    } else {
      _handle!.reload();
    }
  }

  /// The page's path inside its preview, for the strip.
  String get _where {
    final rest = widget.page.replaceFirst(
      RegExp(r'^/v1/proxy/[0-9a-fA-F]+'),
      '',
    );
    return rest.isEmpty ? '/' : rest;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = _url;
    Widget body;
    if (url == null || !webPageFrameSupported) {
      body = _Notice(
        icon: AppIcons.globe,
        title: url == null ? context.l10n.pageUnavailable : context.l10n.opensInYourBrowser,
        text:
            _error ??
            context.l10n.webPagesShowInTheApp,
        action: url == null ? null : (appL10n.data('Open page'), () => _openExternal()),
      );
    } else {
      body = Stack(
        children: [
          Positioned.fill(
            child: webPageFrame(
              key: ValueKey('$url#$_generation'),
              url: url,
              theme: _theme ?? const {},
              onStatus: _status,
              onReady: (h) => _handle = h,
              openExternal: _openExternal,
              interactive: widget.interactive,
              claimGestures: widget.claimGestures,
            ),
          ),
          if (_loading)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(minHeight: 2.5),
            ),
          if (_error != null)
            Positioned(
              left: 12,
              right: 12,
              top: 12,
              child: AppCard(
                child: Padding(
                  padding: context.insets(const EdgeInsets.all(16)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      SizedBox(height: context.space(8)),
                      FilledButton.tonal(
                        onPressed: _reload,
                        child: Text(context.l10n.tryAgain),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }
    if (!widget.showStrip) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 34,
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 12, end: 2)),
          color: context.surfaceColor(SurfaceRole.inset),
          child: Row(
            children: [
              Icon(
                AppIcons.lock,
                size: context.iconSize(14),
                color: scheme.onSurfaceVariant,
              ),
              SizedBox(width: context.space(6)),
              Expanded(
                child: Text(
                  _where,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.small,
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.reload,
                visualDensity: VisualDensity.compact,
                iconSize: context.iconSize(17),
                onPressed: _reload,
                icon: const Icon(AppIcons.refreshCw),
              ),
              IconButton(
                tooltip: context.l10n.openInTheBrowser,
                visualDensity: VisualDensity.compact,
                iconSize: context.iconSize(17),
                onPressed: url == null ? null : () => _openExternal(),
                icon: const Icon(AppIcons.externalLink),
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String text;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: context.insets(const EdgeInsets.all(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: context.iconSize(36), color: scheme.primary),
            SizedBox(height: context.space(10)),
            Text(
              title,
              style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.body),
            ),
            SizedBox(height: context.space(4)),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
            if (action != null) ...[
              SizedBox(height: context.space(12)),
              FilledButton.tonalIcon(
                onPressed: action!.$2,
                icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
                label: Text(action!.$1),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
