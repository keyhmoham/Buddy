import 'dart:typed_data';

/// The browser keeps its own HTTP cache; nothing of files is kept by the app on the web.
class BlobCache {
  BlobCache._();
  static Future<Uint8List?> get(String key) async => null;
  static Future<void> put(String key, Uint8List bytes) async {}
}
