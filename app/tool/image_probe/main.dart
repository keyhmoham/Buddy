// A browser probe: draws N chat pictures from a node the way a chat does and reports each to the console.
// flutter build web -t tool/image_probe/main.dart ; see tool/image_probe/run.js

import 'package:buddy/src/core/network/cached_image.dart';
import 'package:flutter/material.dart';

void main() {
  final q = Uri.base.queryParameters;
  final node = q['node']!;
  final n = int.parse(q['n'] ?? '60');
  final old = q['mode'] == 'old';
  runApp(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Wrap(
        children: [
          for (var i = 0; i < n; i++)
            Builder(builder: (context) {
              final url = '$node/v1/messenger/media/m$i?token=t';
              final provider = old ? ResizeImage(NetworkImage(url), width: 300) : cachedNetworkImage(url, cacheWidth: 300);
              return SizedBox(width: 40, height: 40, child: Image(
                image: provider,
                frameBuilder: (c, child, frame, sync) {
                  if (frame != null) debugPrint('PROBE LOADED $i');
                  return child;
                },
                errorBuilder: (c, e, s) {
                  debugPrint('PROBE FAILED $i $e');
                  return const Icon(Icons.broken_image);
                },
              ));
            }),
        ],
      )),
    ),
  ));
}
