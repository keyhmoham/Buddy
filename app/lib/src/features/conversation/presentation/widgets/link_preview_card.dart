import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/services/buddy_service.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';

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

/// What a page says about itself, as the node read it.
class LinkPreviewData {
  const LinkPreviewData({required this.url, this.title = '', this.description = '', this.site = '', this.image});
  final String url;
  final String title;
  final String description;
  final String site;
  final Uint8List? image;

  factory LinkPreviewData.fromJson(Map<String, dynamic> j) {
    final img = (j['image'] as String?) ?? '';
    final comma = img.indexOf('base64,');
    return LinkPreviewData(
      url: (j['url'] as String?) ?? '',
      title: (j['title'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      site: (j['site'] as String?) ?? '',
      image: comma < 0 ? null : base64Decode(img.substring(comma + 7)),
    );
  }
}

final Map<String, Future<LinkPreviewData?>> _kept = {};

/// The card under a message that holds a web address: site, title, description and a small picture. The node reads the
/// page (the device never connects to the site) and the answer is kept for the session. Nothing shows while it loads or
/// when the page has nothing to show; [enabled] false keeps text that must not leave the device (a chat on the phone) away.
class LinkPreviewCard extends StatefulWidget {
  const LinkPreviewCard({super.key, required this.service, required this.text, required this.color, this.enabled = true, this.load});
  final BuddyService? service;
  final String text;

  /// The bubble's text colour: the card is drawn in it, over a tint of it.
  final Color color;
  final bool enabled;

  /// Replaces the node's call (tests).
  final Future<LinkPreviewData?> Function(String url)? load;

  @override
  State<LinkPreviewCard> createState() => _LinkPreviewCardState();
}

class _LinkPreviewCardState extends State<LinkPreviewCard> {
  Future<LinkPreviewData?>? _future;
  String? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(LinkPreviewCard old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.enabled != widget.enabled) _resolve();
  }

  void _resolve() {
    final url = widget.enabled ? firstLink(widget.text) : null;
    _url = url;
    if (url == null || (widget.load == null && widget.service == null)) {
      _future = null;
      return;
    }
    _future = widget.load != null
        ? widget.load!(url)
        : _kept.putIfAbsent(url, () async {
            try {
              final r = await widget.service!.actionMap('users', 'link_preview', body: {'url': url});
              return LinkPreviewData.fromJson((r['preview'] as Map).cast<String, dynamic>());
            } catch (_) {
              return null;
            }
          });
  }

  @override
  Widget build(BuildContext context) {
    final f = _future;
    if (f == null) return const SizedBox.shrink();
    return FutureBuilder<LinkPreviewData?>(
      future: f,
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final c = widget.color;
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
                  final u = Uri.tryParse(p.url.isEmpty ? (_url ?? '') : p.url);
                  if (u != null) launchUrl(u, mode: LaunchMode.externalApplication);
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  if (p.image != null)
                    AspectRatio(aspectRatio: 1.91, child: Image.memory(p.image!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                  Padding(
                    padding: context.insets(const EdgeInsets.all(8)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      if (p.site.isNotEmpty) Text(p.site, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: context.text.small, color: c.withValues(alpha: .7))),
                      if (p.title.isNotEmpty) Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700), color: c)),
                      if (p.description.isNotEmpty) Text(p.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: context.text.label, color: c.withValues(alpha: .8))),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
