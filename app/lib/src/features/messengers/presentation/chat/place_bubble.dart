import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/map/map_config.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/widgets/avatar.dart';
import 'location_picker.dart' show debugTiles;
import 'message_ops.dart' show parsePlace;

/// A shared place in a chat, the way Telegram shows it: a small map with a pin on it. Tap opens the full map.
class PlaceBubble extends StatelessWidget {
  const PlaceBubble({super.key, required this.geo, this.onOpen, this.label = '', this.width = 250, this.height = 160});
  final String geo;
  final VoidCallback? onOpen;

  /// The place's name, when the network gave one.
  final String label;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = parsePlace(geo.replaceFirst('geo:', ''));
    if (p == null) return Text(geo);
    final at = LatLng(p.lat, p.lng);
    return InkWell(
      key: const ValueKey('location-tile'),
      onTap: onOpen,
      customBorder: context.style.shapeOf(context.corners(12)),
      child: CornerClip(
        corners: context.corners(12),
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: FlutterMap(
                    key: const ValueKey('place-map'),
                    options: MapOptions(
                      initialCenter: at,
                      initialZoom: 15,
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: kMapTileUrl,
                        userAgentPackageName: kMapUserAgent,
                        tileProvider: debugTiles,
                        keepBuffer: 0,
                        panBuffer: 0,
                        maxNativeZoom: 19,
                      ),
                    ],
                  ),
                ),
              ),
              // The pin's tip is the place.
              Center(
                child: Padding(
                  padding: context.insets(const EdgeInsets.only(bottom: 34)),
                  child: Icon(
                    AppIcons.mapPin,
                    size: context.iconSize(40),
                    color: scheme.primary,
                    shadows: const [Shadow(blurRadius: 5, color: Colors.black45)],
                  ),
                ),
              ),
              PositionedDirectional(
                start: 4,
                bottom: 3,
                child: Container(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 5, vertical: 1)),
                  decoration: ShapeDecoration(
                    color: scheme.surface.withValues(alpha: 0.8),
                    shape: context.style.shapeOf(context.corners(5)),
                  ),
                  child: Text(
                    kMapAttribution,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
              if (label.isNotEmpty)
                PositionedDirectional(
                  start: 6,
                  end: 6,
                  top: 6,
                  child: Container(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 3)),
                    decoration: ShapeDecoration(
                      color: scheme.surface.withValues(alpha: 0.88),
                      shape: context.style.shapeOf(context.corners(12)),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(600),
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A shared contact in a chat, the way Telegram shows it: the person's round picture (their initial), their name, their number,
/// and what can be done with it.
class ContactBubble extends StatelessWidget {
  const ContactBubble({super.key, required this.contact, required this.fg, this.mine = false});
  final BridgedContact contact;
  final Color fg;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = contact.name.trim().isEmpty ? contact.phone : contact.name.trim();
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              key: const ValueKey('contact-card'),
              children: [
                AppAvatar(name, size: 48),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700), color: fg),
                      ),
                      if (contact.phone.isNotEmpty)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              contact.phone,
                              style: TextStyle(fontSize: context.text.label, color: fg.withValues(alpha: 0.75)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (contact.phone.isNotEmpty) ...[
              SizedBox(height: context.space(8)),
              Divider(height: 1, color: fg.withValues(alpha: 0.18)),
              InkWell(
                key: const ValueKey('contact-copy'),
                onTap: () {
                  unawaited(Clipboard.setData(ClipboardData(text: contact.phone)));
                  context.showMessage(context.l10n.contactCopied);
                },
                child: Padding(
                  padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
                  child: Text(
                    context.l10n.contactCopy,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.text.body,
                      fontWeight: context.weight(700),
                      color: mine ? fg : scheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
