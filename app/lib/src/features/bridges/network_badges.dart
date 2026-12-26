import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import '../../data/models/space.dart';
import 'network_mark.dart';
import 'platform_traits.dart';

/// The id of the badge for Decillion's own chats (people, agents and rooms that
/// are not on another messenger).
const decillionNetwork = 'decillion';

/// One badge: a messenger and how many chats it has in the list.
class NetworkBadge {
  const NetworkBadge({required this.id, required this.name, required this.chats});
  final String id;
  final String name;
  final int chats;
}

/// The badges to show, Decillion first, then each messenger by how many chats
/// it has (ties by name). A messenger with no chat has no badge, and neither does
/// one that is not connected: [connected] is the set of connected network ids, or
/// null when that is not known yet (then only the chats decide).
List<NetworkBadge> networkBadgesOf(Iterable<ChatSummary> chats, {Set<String>? connected}) {
  var own = 0;
  final byNetwork = <String, int>{};
  for (final c in chats) {
    if (c.isBuddy || c.home) continue;
    if (!c.isBridged) {
      own++;
    } else if (connected == null || connected.map(canonicalNetwork).contains(canonicalNetwork(c.network))) {
      final id = canonicalNetwork(c.network);
      byNetwork[id] = (byNetwork[id] ?? 0) + 1;
    }
  }
  final others = [
    for (final e in byNetwork.entries) NetworkBadge(id: e.key, name: networkName(e.key), chats: e.value),
  ]..sort((a, b) {
      final byCount = b.chats.compareTo(a.chats);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
  return [
    if (own > 0) NetworkBadge(id: decillionNetwork, name: 'Decillion', chats: own),
    ...others,
  ];
}

/// A horizontally scrolling set of badges laid out in two rows (one row when
/// there are only a few). Tapping a badge picks it, and tapping it again clears.
class NetworkBadgeBar extends StatelessWidget {
  const NetworkBadgeBar({super.key, required this.badges, required this.selected, required this.onSelect});

  final List<NetworkBadge> badges;
  final String? selected;
  final ValueChanged<String?> onSelect;

  /// Up to this many badges stay on one row.
  static const singleRowMax = 3;

  @override
  Widget build(BuildContext context) {
    if (badges.isEmpty) return const SizedBox.shrink();
    final twoRows = badges.length > singleRowMax;
    // Alternate between the rows so the first badge is top left and the order reads across.
    final top = <NetworkBadge>[];
    final bottom = <NetworkBadge>[];
    for (var i = 0; i < badges.length; i++) {
      (twoRows && i.isOdd ? bottom : top).add(badges[i]);
    }
    Widget row(List<NetworkBadge> items) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final b in items)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: _BadgeChip(
                  badge: b,
                  selected: selected == b.id,
                  onTap: () => onSelect(selected == b.id ? null : b.id),
                ),
              ),
          ],
        );
    return SingleChildScrollView(
      key: const ValueKey('network-badges'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          row(top),
          if (bottom.isNotEmpty) ...[const SizedBox(height: 8), row(bottom)],
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({required this.badge, required this.selected, required this.onTap});
  final NetworkBadge badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: badge.name,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant)),
        child: InkWell(
          key: ValueKey('network-badge-${badge.id}'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 5, 12, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                badge.id == decillionNetwork
                    ? Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                        child: Text('D', style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w700, fontSize: AppText.small)),
                      )
                    : PlatformBadge(platform: badge.id, size: 22),
                const SizedBox(width: 8),
                Text(
                  badge.name,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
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
