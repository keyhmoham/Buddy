import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../data/stories_seen.dart';
import '../row_avatar.dart';

/// What a ring is called. Stories a person keeps without naming them have no name of their own.
String storyTitle(BuildContext context, Found h) =>
    h.title.isEmpty ? inlineText(context, 'Stories', 'استوری‌ها') : h.title;

String storiesLabel(BuildContext context, Found h, {bool fresh = false}) => h.title.isEmpty
    ? storyTitle(context, h)
    : fresh
    ? inlineText(context, 'New stories of ${h.title}', 'استوری تازه‌ی ${h.title}')
    : inlineText(context, 'Stories of ${h.title}', 'استوری ${h.title}');

/// Round pictures side by side, each with a ring: in the accent while it holds something new, quiet after.
class StoryRings extends StatelessWidget {
  const StoryRings({
    super.key,
    required this.rings,
    required this.api,
    required this.fresh,
    required this.onOpen,
    this.badges = true,
  });
  final List<FoundAt> rings;
  final MessengerApi api;

  /// The [storyKey] of those with something new.
  final Set<String> fresh;
  final ValueChanged<int> onOpen;

  /// Whether each says which network it is on.
  final bool badges;

  static const _picture = 56.0, _ring = _picture + 2 * StoryRing.room;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = TextStyle(fontSize: context.text.small, height: 1.55, color: p.secondary);
    // As high as its names are with the person's own text size.
    final line = MediaQuery.textScalerOf(context).scale(context.text.small) * 1.7;
    final width = _ring + context.space(10);
    return SizedBox(
      height: _ring + context.space(4) + line + context.space(12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
        itemExtent: width,
        itemCount: rings.length,
        itemBuilder: (context, i) {
          final f = rings[i], isNew = fresh.contains(storyKey(f)), title = storyTitle(context, f.hit);
          return Semantics(
            button: true,
            label: storiesLabel(context, f.hit, fresh: isNew),
            onTap: () => onOpen(i),
            excludeSemantics: true,
            child: InkWell(
              key: ValueKey('story-${f.hit.id}'),
              onTap: () => onOpen(i),
              customBorder: context.style.shapeOf(context.corners(AppShape.inner)),
              child: Column(
                children: [
                  StoryRing(
                    size: _picture,
                    fresh: isNew,
                    child: RowAvatar(
                      name: title,
                      url: f.hit.avatar.isEmpty ? null : api.mediaUrl(f.hit.avatar),
                      network: badges ? f.source.platform : '',
                      size: _picture,
                    ),
                  ),
                  SizedBox(height: context.space(4)),
                  Flexible(
                    child: Padding(
                      padding: context.insets(const EdgeInsets.symmetric(horizontal: 2)),
                      child: Text(
                        title,
                        textDirection: textDirectionOf(title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: isNew ? name.copyWith(color: p.ink, fontWeight: context.weight(600)) : name,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The line around a picture that has stories, in the shape the theme gives its pictures.
class StoryRing extends StatelessWidget {
  const StoryRing({super.key, required this.size, required this.fresh, required this.child});

  /// Of the picture inside.
  final double size;
  final bool fresh;
  final Widget child;

  /// Between the picture and the outside of the line.
  static const room = 5.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(room),
      decoration: ShapeDecoration(
        shape: context.style.shapeOf(
          context.avatarBorderRadius(size + 2 * room),
          side: BorderSide(color: fresh ? p.accent : p.track, width: fresh ? 2.5 : 1.5),
        ),
      ),
      child: child,
    );
  }
}
