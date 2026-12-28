import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../core/network/fetch_retry.dart';
import '../../core/utils/file_ids.dart';
import '../../domain/models/uploaded_file.dart';
import '../navigation/app_routes.dart';

/// Opens a file that lives at [url] (a messenger's photo, video, document…) in the one viewer every chat uses: the
/// same one a Decillion chat or a space opens its files in (see [AppRoutes.openSharedFile]).
Future<void> openMediaUrl(
  BuildContext context, {
  required String url,
  String name = '',
  String mime = '',
  int size = 0,
  Map<String, String> headers = const {},
}) {
  if (url.isEmpty) return Future.value();
  final file = UploadedFile(id: sharedFileIdOf(url), name: name, mime: mime, size: size, contentUrl: url);
  return AppRoutes.current.openSharedFile(
    context,
    file: file,
    url: url,
    headers: headers,
    download: (_) => _bytesOf(url),
  );
}

Future<Uint8List> _bytesOf(String url) async {
  final answer = await getWithRetry(url, limit: true);
  if (answer.statusCode != 200) throw StateError('HTTP ${answer.statusCode}');
  return answer.bodyBytes;
}
