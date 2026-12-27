import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../data/link_previews.dart';

final _urlRe = RegExp(r'''\bhttps?://[^\s<>"'`]+''', caseSensitive: false);
final _pictureRe = RegExp(r'\.(png|jpe?g|gif|webp|svg|bmp|avif|mp4|webm|mov)$', caseSensitive: false);

/// The first web address in a message that deserves a card: not inside code, not a picture or a clip.
String? firstLink(String? text) {
  if (text == null || text.isEmpty) return null;
  final plain = text.replaceAll(RegExp(r'```[\s\S]*?```'), ' ').replaceAll(RegExp(r'`[^`\n]*`'), ' ');
  for (final m in _urlRe.allMatches(plain)) {
    var url = m.group(0)!.replaceAll(RegExp(r'[.,;:!?]+$'), '');
    // A closing bracket belongs to the address only when it closes one the address opened (a wiki page's "(b)").
    while (url.endsWith(')') || url.endsWith(']')) {
      final close = url[url.length - 1];
      final open = close == ')' ? '(' : '[';
      if (close.allMatches(url).length <= open.allMatches(url).length) break;
      url = url.substring(0, url.length - 1).replaceAll(RegExp(r'[.,;:!?]+$'), '');
    }
    final u = Uri.tryParse(url);
    if (u == null || !u.hasAuthority || !u.host.contains('.') || _pictureRe.hasMatch(u.path)) continue;
    return u.toString();
  }
  return null;
}

/// The card under a message that holds a web address: site, title, description and a small picture. The node reads the
/// page (the device never connects to the site) and the answer is kept for the session. Nothing shows while it loads or
/// when the page has nothing to show; [enabled] false keeps text that must not leave the device (a chat on the phone) away.
class LinkPreviewCard extends ConsumerWidget {
  const LinkPreviewCard({super.key, required this.text, required this.color, this.enabled = true});
  final String text;

  /// The bubble's text colour: the card is drawn in it, over a tint of it.
  final Color color;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = enabled ? firstLink(text) : null;
    final p = url == null ? null : ref.watch(linkPreviewProvider(url)).value;
    if (p == null) return const SizedBox.shrink();
    final c = color;
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 6)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Material(
          color: c.withValues(alpha: .10),
          shape: context.style.shape(context.corner(12), side: BorderSide(color: c.withValues(alpha: .25))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              final u = Uri.tryParse(p.url.isEmpty ? url! : p.url);
              if (u != null) launchUrl(u, mode: LaunchMode.externalApplication);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (p.image != null)
                  AspectRatio(
                    aspectRatio: 1.91,
                    child: Image.memory(
                      p.image!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                Padding(
                  padding: context.insets(const EdgeInsets.all(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.site.isNotEmpty)
                        Text(
                          p.site,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.small, color: c.withValues(alpha: .7)),
                        ),
                      if (p.title.isNotEmpty)
                        Text(
                          p.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700), color: c),
                        ),
                      if (p.description.isNotEmpty)
                        Text(
                          p.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.label, color: c.withValues(alpha: .8)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
