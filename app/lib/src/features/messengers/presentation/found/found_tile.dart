import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../domain/models/found_at.dart';
import '../chat/media_view.dart' show durationLabel;
import '../network_mark.dart';
import 'found_sheets.dart';
import 'picture_post.dart';

/// Pictures side by side, three on a phone and more where there is room.
SliverGridDelegate foundGrid(double width) => SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: (width / 130).floor().clamp(3, 6),
  mainAxisSpacing: 4,
  crossAxisSpacing: 4,
);

/// A picture or video something was found by, as one square of a grid. Its corner says when there is more to it than the
/// picture: that it plays and how long, or that there are several.
class FoundTile extends StatelessWidget {
  const FoundTile({super.key, required this.found, required this.api, required this.onTap, this.badge = false});
  final FoundAt found;
  final MessengerApi api;
  final VoidCallback onTap;

  /// Whether it says which network it is on.
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = found.hit, m = h.message;
    final media = h.medias.firstOrNull;
    final url = (media?.still ?? '').isEmpty ? null : api.mediaUrl(media!.still);
    final moves = media?.isVideo ?? false, many = h.medias.length > 1;
    final length = media?.durationMs ?? 0;
    return Semantics(
      button: true,
      label: [
        if (h.where.isNotEmpty) h.where,
        if (many)
          inlineText(context, '${h.medias.length} pictures', '${h.medias.length} تصویر')
        else if (moves)
          inlineText(context, 'Video', 'ویدیو'),
        if ((m?.body ?? '').isNotEmpty) m!.body,
      ].join(' '),
      excludeSemantics: true,
      onTap: onTap,
      child: CornerClip(
        corners: context.corners(AppShape.control),
        child: Material(
          color: scheme.surfaceContainerHighest,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SensitiveCover(
                  compact: true,
                  covered: h.sensitive,
                  child: url != null
                      ? FoundPicture(url: url)
                      : Center(
                          child: Icon(
                            media == null || moves || media.mime.isEmpty ? AppIcons.circlePlay : AppIcons.image,
                            size: context.iconSize(34),
                            color: scheme.primary,
                          ),
                        ),
                ),
                if (badge)
                  PositionedDirectional(
                    start: 4,
                    bottom: 4,
                    child: NetworkMark(network: found.source.platform, size: 16),
                  ),
                if (length > 0)
                  PositionedDirectional(
                    end: 5,
                    bottom: 5,
                    child: MediaTag(localDigits(context, durationLabel(length))),
                  ),
                if (many || (moves && url != null))
                  PositionedDirectional(
                    end: 6,
                    top: 6,
                    child: Icon(
                      many ? AppIcons.layers : AppIcons.play,
                      size: context.iconSize(18),
                      color: Colors.white,
                      shadows: const [Shadow(blurRadius: 6)],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
