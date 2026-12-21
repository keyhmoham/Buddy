import 'dart:io' show File;

import 'package:flutter/widgets.dart';

/// A browser keeps its own HTTP cache for the page, so the web build asks it.
ImageProvider cachedNetworkImage(String url, {int? cacheWidth}) {
  final base = NetworkImage(url);
  return cacheWidth == null ? base : ResizeImage(base, width: cacheWidth);
}

/// A browser keeps its own HTTP cache; there is no file to hand a player.
Future<File?> localMedia(String url, {required int maxBytes, bool wait = true}) async => null;
