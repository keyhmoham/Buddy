import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import '../widgets/network_content_image.dart';
import 'rich_post_blocks.dart';
import '../../design/widgets/corner_clip.dart';

/// Builds a rich [TextSpan] from inline tokens.
InlineSpan inline(
  BuildContext context,
  List<InlineToken> tokens, {
  Future<void> Function(String)? onLinkTap,
  Map<String, String> headers = const {},
  String Function(String url)? resolveUrl,
  double? fontSize,
}) {
  final scheme = Theme.of(context).colorScheme;
  return TextSpan(children: [
    for (final t in tokens)
      _tokenSpan(context, t, scheme,
          onLinkTap: onLinkTap,
          headers: headers,
          resolveUrl: resolveUrl,
          fontSize: fontSize),
  ]);
}

InlineSpan _tokenSpan(
  BuildContext context,
  InlineToken t,
  ColorScheme scheme, {
  Future<void> Function(String)? onLinkTap,
  Map<String, String> headers = const {},
  String Function(String url)? resolveUrl,
  double? fontSize,
}) {
  // A heading's runs keep its size.
  final size = fontSize ?? context.text.body;
  final base =
      TextStyle(fontSize: size, color: scheme.onSurface);
  switch (t.kind) {
    case InlineKind.bold:
      return TextSpan(
          text: t.text, style: base.copyWith(fontWeight: context.weight(700)));
    case InlineKind.italic:
      return TextSpan(
          text: t.text, style: base.copyWith(fontStyle: FontStyle.italic));
    case InlineKind.strike:
      return TextSpan(
          text: t.text,
          style: base.copyWith(
              decoration: TextDecoration.lineThrough,
              color: scheme.onSurfaceVariant));
    case InlineKind.code:
      return TextSpan(
          text: t.text,
          style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: size - 1,
              color: scheme.primary,
              backgroundColor: context.surfaceColor(SurfaceRole.inset)));
    case InlineKind.link:
      return WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GestureDetector(
            onTap: () async {
              if (onLinkTap != null) {
                await onLinkTap(t.href ?? '');
                return;
              }
              final uri = Uri.tryParse(t.href ?? '');
              if (uri != null) {
                try {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } catch (_) {}
              }
            },
            child: Text('${t.text} ↗',
                style: TextStyle(
                    fontSize: context.text.body,
                    fontWeight: context.weight(700),
                    color: scheme.primary,
                    decoration: TextDecoration.underline,
                    decorationColor: scheme.primary.withValues(alpha: .5))),
          ));
    case InlineKind.mention:
      return TextSpan(
          text: t.text,
          style: TextStyle(
              fontSize: context.text.body,
              fontWeight: context.weight(700),
              color: scheme.primary));
    case InlineKind.image:
      final raw = t.href ?? '';
      if (raw.isEmpty) return TextSpan(text: t.text, style: base);
      final url = resolveUrl?.call(raw) ?? raw;
      if (url == blockedMediaUrl) {
        return TextSpan(text: '[${t.text.isEmpty ? 'image' : t.text}]', style: base);
      }
      return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
            child: CornerClip(
              corners: context.corners(12),
              child: NetworkContentImage(
                  url: url,
                  headers: headers,
                  width: 220,
                  fit: BoxFit.fitWidth,
                  errorBuilder: (_, __, ___) => mediaFallback(
                      AppIcons.image, context.l10n.image2(raw))),
            ),
          ));
    case InlineKind.text:
      return TextSpan(text: t.text, style: base);
  }
}

/// What a host's `resolveUrl` returns for media it will not load. The block then
/// says so instead of fetching: an address written by someone else (or by an
/// agent that read someone else's message) must not make the app request it.
const blockedMediaUrl = 'blocked://external-media';

Widget mediaFallback(IconData icon, String label) =>
    Builder(builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        height: 140,
        alignment: Alignment.center,
        color: context.surfaceColor(SurfaceRole.inset),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: context.iconSize(30), color: scheme.onSurfaceVariant),
          SizedBox(height: context.space(6)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant)),
        ]),
      );
    });
