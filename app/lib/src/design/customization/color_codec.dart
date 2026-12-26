import 'package:flutter/painting.dart';

String colorToHex(Color c) =>
    c.toARGB32().toRadixString(16).padLeft(8, '0');

Color? parseColor(Object? raw) {
  if (raw == null) return null;
  if (raw is int) return Color(raw);
  if (raw is! String) return null;
  var hex = raw.startsWith('#') ? raw.substring(1) : raw;
  if (hex.length == 6) hex = 'ff$hex';
  if (hex.length != 8) return null;
  final value = int.tryParse(hex, radix: 16);
  if (value == null) return null;
  return Color(value);
}

List<Color> parseColorList(Object? raw) {
  if (raw is! List) return const [];
  final out = <Color>[];
  for (final item in raw) {
    final c = parseColor(item);
    if (c != null) out.add(c);
  }
  return out;
}
