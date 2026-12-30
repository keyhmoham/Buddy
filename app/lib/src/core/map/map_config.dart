/// Where the map's pictures and place names come from. The defaults are OpenStreetMap's public servers, which are free to use under
/// their policies (https://operations.osmfoundation.org/policies/tiles/, https://operations.osmfoundation.org/policies/nominatim/):
/// credit is always shown on the map, nothing is fetched ahead of what is on screen, a place is searched only when the person asks
/// (never while typing), and a place's name is looked up at most once a second. They carry no promise of service, so a deployment
/// that outgrows them points these at its own tile server and Nominatim at build time:
///
///   --dart-define=MAP_TILE_URL=https://tiles.example.com/{z}/{x}/{y}.png
///   --dart-define=GEOCODER_URL=https://nominatim.example.com
///   --dart-define=MAP_ATTRIBUTION="© OpenStreetMap contributors"
const String kMapTileUrl = String.fromEnvironment(
  'MAP_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);
const String kGeocoderUrl = String.fromEnvironment('GEOCODER_URL', defaultValue: 'https://nominatim.openstreetmap.org');
const String kMapAttribution = String.fromEnvironment('MAP_ATTRIBUTION', defaultValue: '© OpenStreetMap contributors');
const String kMapCopyrightUrl = String.fromEnvironment(
  'MAP_COPYRIGHT_URL',
  defaultValue: 'https://www.openstreetmap.org/copyright',
);

/// Names the app to the tile server (a browser sends its own Referer; the policy asks for one that identifies the app).
const String kMapUserAgent = 'TootiMessenger/1.0';
