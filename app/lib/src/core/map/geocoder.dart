import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'map_config.dart';

/// A named place on the map.
class MapPlace {
  const MapPlace({required this.lat, required this.lng, required this.name, this.address = ''});
  final double lat, lng;

  /// The short name (a shop, a street); empty for a bare point.
  final String name;

  /// The rest of the address.
  final String address;

  String get title => name.isNotEmpty ? name : (address.isNotEmpty ? address : coordinates);
  String get coordinates => '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
}

/// Looks places up by name and by point. A test gives its own.
abstract class Geocoder {
  Future<List<MapPlace>> search(String query, {String language = 'en'});
  Future<MapPlace?> reverse(double lat, double lng, {String language = 'en'});
}

/// Nominatim. Its policy: one request a second at most, no search while typing, results kept so the same place is not asked twice.
class NominatimGeocoder implements Geocoder {
  NominatimGeocoder({http.Client? client, String? base})
    : _http = client ?? http.Client(),
      _base = (base ?? kGeocoderUrl).replaceAll(RegExp(r'/+$'), '');
  final http.Client _http;
  final String _base;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  final Map<String, MapPlace?> _seen = {};

  Future<void> _turn() async {
    final wait = _last.add(const Duration(milliseconds: 1100)).difference(DateTime.now());
    _last = DateTime.now().add(wait.isNegative ? Duration.zero : wait);
    if (!wait.isNegative) await Future<void>.delayed(wait);
  }

  @override
  Future<List<MapPlace>> search(String query, {String language = 'en'}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    await _turn();
    final res = await _http.get(
      Uri.parse('$_base/search').replace(
        queryParameters: {
          'q': q,
          'format': 'jsonv2',
          'limit': '10',
          'addressdetails': '0',
          'accept-language': language,
        },
      ),
    );
    if (res.statusCode != 200) throw StateError('HTTP ${res.statusCode}');
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    return [
      for (final j in list.whereType<Map<String, dynamic>>())
        if (double.tryParse('${j['lat']}') != null && double.tryParse('${j['lon']}') != null)
          _place(j, double.parse('${j['lat']}'), double.parse('${j['lon']}')),
    ];
  }

  @override
  Future<MapPlace?> reverse(double lat, double lng, {String language = 'en'}) async {
    final key = '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)},$language';
    if (_seen.containsKey(key)) return _seen[key];
    await _turn();
    final res = await _http.get(
      Uri.parse('$_base/reverse').replace(
        queryParameters: {'lat': '$lat', 'lon': '$lng', 'format': 'jsonv2', 'zoom': '18', 'accept-language': language},
      ),
    );
    if (res.statusCode != 200) throw StateError('HTTP ${res.statusCode}');
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    final p = j is Map<String, dynamic> && j['error'] == null ? _place(j, lat, lng) : null;
    _seen[key] = p;
    return p;
  }

  MapPlace _place(Map<String, dynamic> j, double lat, double lng) {
    final full = '${j['display_name'] ?? ''}';
    final name = '${j['name'] ?? ''}';
    var rest = full;
    if (name.isNotEmpty && full.startsWith(name)) {
      rest = full.substring(name.length).replaceFirst(RegExp(r'^[,\s،]+'), '');
    }
    return MapPlace(lat: lat, lng: lng, name: name, address: rest);
  }

  void close() => _http.close();
}
