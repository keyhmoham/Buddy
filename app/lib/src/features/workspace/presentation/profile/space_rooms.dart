import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/space.dart';
import '../../../conversation/presentation/widgets/new_room_dialog.dart';
import '../../../../design/customization/app_style.dart';

/// The rooms of a space, with what the reader may do about them: a null
/// callback leaves its control out.
class SpaceRooms extends StatelessWidget {
  const SpaceRooms({
    super.key,
    required this.rooms,
    this.onOpen,
    this.onCreate,
    this.onDelete,
  });
  final List<WorkspaceRoom> rooms;
  final ValueChanged<WorkspaceRoom>? onOpen;
  final VoidCallback? onCreate;
  final ValueChanged<WorkspaceRoom>? onDelete;

  @override
  Widget build(BuildContext context) => ProfileSection(
    title: context.l10n.rooms,
    children: [
      for (final room in rooms)
        AppRow(
          key: ValueKey('room-${room.id}-${room.name}'),
          leading: IconTile(roomIcons[room.icon] ?? AppIcons.messagesSquare),
          title: room.name,
          titleDirection: scriptDirectionOf(room.name),
          subtitle: room.topic.isEmpty
              ? null
              : Text(
                  room.topic,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
          end: onDelete != null
              ? _menu(context, room)
              : onOpen != null
              ? const RowArrow()
              : null,
          onTap: onOpen == null ? null : () => onOpen!(room),
        ),
      if (rooms.isEmpty)
        SizedBox(
          height: context.metrics.row,
          child: Center(
            child: Text(
              context.l10n.noRoomsYet,
              style: AppRow.subtitleStyle(context),
            ),
          ),
        ),
      if (onCreate != null)
        AppRow(
          key: const ValueKey('new-room'),
          leading: const IconTile(AppIcons.plus),
          title: context.l10n.newRoom,
          titleColor: context.palette.accentText,
          onTap: onCreate,
        ),
    ],
  );

  Widget _menu(BuildContext context, WorkspaceRoom room) => Builder(
    builder: (button) => RoundAction(
      tooltip: context.l10n.more,
      icon: AppIcons.moreHorizontal,
      onPressed: () async {
        final picked = await showButtonMenu<bool>(button, [
          menuItem(true, AppIcons.trash2, context.l10n.deleteRoom, danger: true),
        ]);
        if (picked == true) onDelete!(room);
      },
    ),
  );
}
