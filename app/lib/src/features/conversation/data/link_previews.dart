import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';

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

/// The card of a page, read once by the node; null when the page says nothing.
final linkPreviewProvider = FutureProvider.family<LinkPreviewData?, String>((ref, url) async {
  try {
    final answer = await ref.watch(buddyServiceProvider).actionMap('users', 'link_preview', body: {'url': url});
    return LinkPreviewData.fromJson(asJsonMap(answer['preview']));
  } catch (_) {
    return null;
  }
});
