/// Reads values of a decoded JSON answer without trusting its shape: what is
/// not there, or is something else, becomes the empty value.
library;

Map<String, dynamic> asJsonMap(Object? value) => value is Map
    ? value.map((key, item) => MapEntry('$key', item))
    : <String, dynamic>{};

List<dynamic> asJsonList(Object? value) => value is List ? value : const [];

/// The maps of a list; anything else in it is left out.
List<Map<String, dynamic>> asJsonMaps(Object? value) => [
  for (final item in asJsonList(value))
    if (item is Map) asJsonMap(item),
];

double asJsonNum(Object? value, {double fallback = 0}) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;
