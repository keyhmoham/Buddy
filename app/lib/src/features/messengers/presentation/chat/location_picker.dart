import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/map/geocoder.dart';
import '../../../../core/map/map_config.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import 'device_location.dart';

export '../../../../core/map/geocoder.dart' show MapPlace;

/// The place picker: a map with a pin in the middle, the way Telegram's is. Drag the map to put the pin where the place is and send it,
/// send where you are now, or search for a place by name. Returns the place to send, or null when the person went back.
///
/// [asLink] says the network has no map pin, so the place goes as a link to it (the page tells the person so).
Future<MapPlace?> pickLocation(
  BuildContext context, {
  bool asLink = false,
  Geocoder? geocoder,
  Future<Fix> Function()? locate,
  TileProvider? tiles,
}) => Navigator.of(context).push<MapPlace>(
  MaterialPageRoute(
    builder: (_) => LocationPickerPage(
      asLink: asLink,
      geocoder: geocoder ?? debugGeocoder,
      locate: locate ?? debugLocate,
      tiles: tiles ?? debugTiles,
    ),
  ),
);

/// A test's own sources (set only by tests), used when the caller gives none (so a widget test never reaches the network or the device's position).
Geocoder? debugGeocoder;
Future<Fix> Function()? debugLocate;
TileProvider? debugTiles;

class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({
    super.key,
    this.asLink = false,
    this.geocoder,
    this.locate,
    this.tiles,
  });
  final bool asLink;
  final Geocoder? geocoder;
  final Future<Fix> Function()? locate;

  /// A test's own tile source (so no picture is fetched).
  final TileProvider? tiles;

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  final _map = MapController();
  final _query = TextEditingController();
  final _queryFocus = FocusNode();
  late final Geocoder _geo = widget.geocoder ?? NominatimGeocoder();

  LatLng _center = const LatLng(30, 20);
  double _zoom = 2.5;
  bool _ready = false;
  bool _movePending = false; // the position came before the map was ready
  bool _moving = false;
  Timer? _settle;
  MapPlace? _under; // what the pin is on, once known
  bool _lookingUp = false;
  MapPlace?
  _chosen; // a searched place the pin was moved to (it keeps its name)

  Fix? _fix;
  bool _locating = true;
  FixProblem? _problem;

  bool _searching = false;
  bool _searched = false;
  bool _busy = false;
  String _error = '';
  List<MapPlace> _results = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_locateMe(first: true));
  }

  @override
  void dispose() {
    _settle?.cancel();
    _query.dispose();
    _queryFocus.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _locateMe({bool first = false}) async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      final fix = await (widget.locate ?? deviceFix)();
      if (!mounted) return;
      setState(() {
        _fix = fix;
        _locating = false;
      });
      _goTo(LatLng(fix.lat, fix.lng), zoom: 16, byFix: true);
    } on FixException catch (e) {
      if (mounted) {
        setState(() {
          _locating = false;
          _problem = e.problem;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _locating = false;
          _problem = FixProblem.off;
        });
      }
    }
  }

  void _goTo(LatLng p, {double? zoom, bool byFix = false, MapPlace? chosen}) {
    _chosen = chosen;
    _under = chosen;
    _center = p;
    if (zoom != null) _zoom = zoom;
    if (_ready) {
      _map.move(p, zoom ?? _map.camera.zoom);
    } else {
      _movePending = true;
    }
    setState(() {});
    if (chosen == null) _settleSoon();
  }

  void _onMoved(MapCamera camera, bool byUser) {
    _center = camera.center;
    _zoom = camera.zoom;
    if (!byUser) return;
    _settle?.cancel();
    setState(() {
      _moving = true;
      _chosen = null;
      _under = null;
    });
    _settleSoon();
  }

  void _settleSoon() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted) return;
      setState(() => _moving = false);
      // Too far out to be a place: the name of a country is no help.
      if (_zoom < 10) return;
      final at = _center;
      setState(() => _lookingUp = true);
      MapPlace? p;
      try {
        p = await _geo.reverse(
          at.latitude,
          at.longitude,
          language: Localizations.localeOf(context).languageCode,
        );
      } catch (_) {}
      if (!mounted || _center != at) return;
      setState(() {
        _under = p;
        _lookingUp = false;
      });
    });
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = '';
      _searched = true;
    });
    try {
      final r = await _geo.search(
        q,
        language: Localizations.localeOf(context).languageCode,
      );
      if (mounted) setState(() => _results = r);
    } catch (_) {
      if (mounted) {
        setState(() {
          _results = const [];
          _error = context.l10n.locSearchFailed;
        });
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  void _openSearch() {
    setState(() => _searching = true);
    _queryFocus.requestFocus();
  }

  void _closeSearch() {
    _query.clear();
    _queryFocus.unfocus();
    setState(() {
      _searching = false;
      _searched = false;
      _results = const [];
      _error = '';
    });
  }

  void _pickResult(MapPlace p) {
    _closeSearch();
    _goTo(LatLng(p.lat, p.lng), zoom: 17, chosen: p);
  }

  void _sendSelected() {
    final c = _center;
    final p = _chosen;
    Navigator.pop(
      context,
      MapPlace(
        lat: c.latitude,
        lng: c.longitude,
        name: p?.name ?? '',
        address: p?.address ?? '',
      ),
    );
  }

  void _sendHere() {
    final f = _fix;
    if (f == null) return;
    Navigator.pop(context, MapPlace(lat: f.lat, lng: f.lng, name: ''));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: _zoom,
                      minZoom: 2,
                      maxZoom: 19,
                      onMapReady: () {
                        _ready = true;
                        if (_movePending) {
                          _movePending = false;
                          _map.move(_center, _zoom);
                        }
                      },
                      onPositionChanged: (camera, byUser) =>
                          _onMoved(camera, byUser),
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: kMapTileUrl,
                        userAgentPackageName: kMapUserAgent,
                        tileProvider: widget.tiles,
                        // Nothing is fetched beyond what is on screen (the tile servers' policy).
                        keepBuffer: 1,
                        panBuffer: 0,
                        maxNativeZoom: 19,
                      ),
                      if (_fix != null)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: LatLng(_fix!.lat, _fix!.lng),
                              radius: _fix!.accuracy.clamp(5, 2000).toDouble(),
                              useRadiusInMeter: true,
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderColor: scheme.primary.withValues(
                                alpha: 0.4,
                              ),
                              borderStrokeWidth: 1,
                            ),
                          ],
                        ),
                      if (_fix != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(_fix!.lat, _fix!.lng),
                              width: 22,
                              height: 22,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      blurRadius: 4,
                                      color: Colors.black38,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                // The credit the tile servers' policy asks for, always visible, just above the panel.
                PositionedDirectional(
                  start: 8,
                  bottom: 6,
                  child: GestureDetector(
                    key: const ValueKey('map-attribution'),
                    onTap: () =>
                        unawaited(launchUrl(Uri.parse(kMapCopyrightUrl))),
                    child: Container(
                      padding: context.insets(const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      )),
                      decoration: ShapeDecoration(
                        color: scheme.surface.withValues(alpha: 0.85),
                        shape: context.style.shapeOf(context.corners(12)),
                      ),
                      child: Text(
                        kMapAttribution,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: context.text.small,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                // The pin: its tip is the point. It lifts while the map moves.
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: context.insets(EdgeInsets.only(bottom: _moving ? 78 : 48)),
                        child: Icon(
                          AppIcons.mapPin,
                          key: const ValueKey('map-pin'),
                          size: context.iconSize(48),
                          color: scheme.primary,
                          shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black38),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // The bar: back, title or search field, search.
                Positioned(
                  top: top + 8,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      _round(
                        context,
                        icon: AppIcons.chevronBack,
                        tip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onTap: () => _searching
                            ? _closeSearch()
                            : Navigator.maybePop(context),
                      ),
                      SizedBox(width: context.space(8)),
                      Expanded(
                        child: Container(
                          height: 48,
                          padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
                          decoration: ShapeDecoration(
                            color: scheme.surface.withValues(alpha: 0.94),
                            shape: context.style.shapeOf(context.corners(28)),
                            shadows: const [
                              BoxShadow(blurRadius: 8, color: Colors.black26),
                            ],
                          ),
                          alignment: AlignmentDirectional.centerStart,
                          child: _searching
                              ? TextField(
                                  key: const ValueKey('place-search'),
                                  controller: _query,
                                  focusNode: _queryFocus,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (_) => _search(),
                                  decoration: InputDecoration(
                                    hintText: l10n.locSearchHint,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                )
                              : InkWell(
                                  onTap: _openSearch,
                                  child: Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      l10n.locTitle,
                                      style: TextStyle(
                                        fontSize: context.text.lead,
                                        fontWeight: context.weight(700),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      SizedBox(width: context.space(8)),
                      _round(
                        context,
                        key: const ValueKey('place-search-button'),
                        icon: _searching
                            ? AppIcons.search
                            : AppIcons.search,
                        tip: l10n.locSearchHint,
                        onTap: _searching ? _search : _openSearch,
                      ),
                    ],
                  ),
                ),
                // The way back to the person's own position.
                if (!_searching)
                  PositionedDirectional(
                    end: 12,
                    bottom: 12,
                    child: _round(
                      context,
                      key: const ValueKey('place-locate'),
                      icon: _locating
                          ? AppIcons.locate
                          : AppIcons.locateFixed,
                      tip: l10n.locMyLocation,
                      onTap: () => _fix != null
                          ? _goTo(
                              LatLng(_fix!.lat, _fix!.lng),
                              zoom: 16,
                              byFix: true,
                            )
                          : unawaited(_locateMe()),
                    ),
                  ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _searching
                  ? _resultsPanel(context)
                  : _actionsPanel(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _round(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String tip,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: key,
      color: scheme.surface.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tip,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, {required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 8,
      shape: context.style.shapeOf(BorderRadius.vertical(top: Radius.circular(context.corner(20)))),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(top: false, child: child),
    );
  }

  Widget _actionsPanel(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final p = _under;
    final fix = _fix;
    final selectedSub = _moving
        ? l10n.locMoving
        : (_lookingUp
              ? l10n.locLookingUp
              : (p == null
                    ? '${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}'
                    : (p.name.isNotEmpty && p.address.isNotEmpty
                          ? '${p.name}, ${p.address}'
                          : p.title)));
    final hereSub = _locating
        ? l10n.locFinding
        : fix != null
        ? l10n.locAccurate(fix.accuracy.round())
        : (_problem == FixProblem.denied ? l10n.locDenied : l10n.locOff);
    return _panel(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: context.space(8)),
          _row(
            context,
            key: const ValueKey('place-send-selected'),
            icon: AppIcons.mapPin,
            color: scheme.primary,
            title: l10n.locSendSelected,
            subtitle: selectedSub,
            onTap: _moving ? null : _sendSelected,
          ),
          Divider(height: 1, indent: 72, color: scheme.outlineVariant),
          _row(
            context,
            key: const ValueKey('place-send-here'),
            icon: AppIcons.locateFixed,
            color: const Color(0xFF2E9E6B),
            title: l10n.locSendCurrent,
            subtitle: hereSub,
            onTap: fix == null ? null : _sendHere,
            busy: _locating,
          ),
          if (widget.asLink)
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(
                AppSpacing.md,
                4,
                AppSpacing.md,
                AppSpacing.sm,
              )),
              child: Row(
                children: [
                  Icon(
                    AppIcons.link,
                    size: context.iconSize(16),
                    color: scheme.onSurfaceVariant,
                  ),
                  SizedBox(width: context.space(6)),
                  Expanded(
                    child: Text(
                      l10n.locAsLink,
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(height: context.space(8)),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool busy = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        )),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: onTap == null
                  ? scheme.surfaceContainerHighest
                  : color,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      icon,
                      color: onTap == null
                          ? scheme.onSurfaceVariant
                          : Colors.white,
                    ),
            ),
            SizedBox(width: context.space(AppSpacing.sm)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: context.text.lead,
                      fontWeight: context.weight(600),
                      color: onTap == null
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                  SizedBox(height: context.space(2)),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.label,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultsPanel(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final height = MediaQuery.sizeOf(context).height * 0.45;
    return _panel(
      context,
      child: SizedBox(
        height: height,
        child: _busy
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : _error.isNotEmpty
            ? Center(
                child: Text(_error, style: TextStyle(color: scheme.error)),
              )
            : !_searched
            ? Center(
                child: Padding(
                  padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
                  child: Text(
                    l10n.locSearchTip,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              )
            : _results.isEmpty
            ? Center(
                child: Text(
                  l10n.locNoResults,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            : ListView.separated(
                padding: context.insets(const EdgeInsets.only(top: 8)),
                itemCount: _results.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  indent: 72,
                  color: scheme.outlineVariant,
                ),
                itemBuilder: (context, i) {
                  final r = _results[i];
                  return ListTile(
                    key: ValueKey('place-result-$i'),
                    leading: CircleAvatar(
                      backgroundColor: scheme.surfaceContainerHighest,
                      child: Icon(
                        AppIcons.mapPin,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(
                      r.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: r.name.isNotEmpty && r.address.isNotEmpty
                        ? Text(
                            r.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : null,
                    onTap: () => _pickResult(r),
                  );
                },
              ),
      ),
    );
  }
}
