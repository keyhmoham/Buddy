import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import 'profile/entity_profile.dart';
import 'workspace_controller.dart';
import '../../../design/customization/app_style.dart';

/// The picture of a [LibraryCard].
const _pictureSize = 36.0;

/// The one row of the space's side panel: a picture or a sign, a name with a
/// line under it, and small buttons at its end.
class LibraryCard extends StatelessWidget {
  const LibraryCard({
    super.key,
    required this.title,
    this.leading,
    this.icon,
    this.subtitle = '',
    this.dot,
    this.selected = false,
    this.onTap,
    this.buttons = const [],
  });
  final String title;

  /// The picture; without it [icon] stands on a tile.
  final Widget? leading;
  final IconData? icon;
  final String subtitle;

  /// A small light before the [subtitle].
  final Color? dot;
  final bool selected;
  final VoidCallback? onTap;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final shape = context.style.shapeOf(ThemeChrome.cardCorners(context));
    final small = TextStyle(fontSize: context.text.small);
    return Material(
      color: ThemeChrome.cardFillColor(context, selected: selected),
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            children: [
              leading ?? _Sign(icon!),
              SizedBox(width: context.space(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(fontWeight: context.weight(700)),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      SizedBox(height: context.space(3)),
                      Row(
                        children: [
                          if (dot != null) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: dot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: context.space(5)),
                          ],
                          Expanded(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: small.copyWith(
                                color: context.palette.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              ...buttons,
            ],
          ),
        ),
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: _pictureSize,
    height: _pictureSize,
    decoration: ShapeDecoration(
      color: context.surfaceColor(SurfaceRole.inset),
      shape: context.style.shapeOf(context.corners(AppShape.control)),
    ),
    child: Icon(
      icon,
      size: context.iconSize(19),
      color: context.palette.accentText,
    ),
  );
}

/// A small button at the end of a [LibraryCard].
class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    visualDensity: VisualDensity.compact,
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: context.iconSize(17), color: color),
  );
}

class LibraryRoomCard extends StatelessWidget {
  const LibraryRoomCard({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    this.dependencies,
    this.spaceId = '',
  });
  final String name;
  final bool selected;
  final VoidCallback onTap;
  final AppDependencies? dependencies;
  final String spaceId;

  @override
  Widget build(BuildContext context) {
    final hall = name == WorkspaceController.hallRoom;
    return LibraryCard(
      title: name,
      leading: AppAvatar(
        name,
        size: _pictureSize,
        icon: hall ? AppIcons.feed : null,
      ),
      selected: selected,
      onTap: onTap,
      buttons: [
        // The hall is the space's feed, not a room of it.
        if (!hall)
          _CardButton(
            icon: AppIcons.info,
            tooltip: context.l10n.roomProfile,
            onPressed: () => unawaited(
              openEntityProfile(
                context,
                dependencies,
                section: 'Rooms',
                title: name,
                spaceId: spaceId,
              ),
            ),
          ),
      ],
    );
  }
}

class LibraryBotCard extends StatelessWidget {
  const LibraryBotCard({
    super.key,
    required this.bot,
    this.dependencies,
    this.spaceId = '',
    this.onRemove,
  });
  final Bot bot;
  final AppDependencies? dependencies;
  final String spaceId;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => LibraryCard(
    title: bot.name,
    leading: BotAvatar(bot: bot, size: _pictureSize),
    subtitle: '${bot.kind} · ${bot.vmType} · ${bot.status}',
    onTap: () => unawaited(
      openEntityProfile(
        context,
        dependencies,
        section: 'Agents',
        title: bot.name,
        id: bot.id,
        spaceId: spaceId,
      ),
    ),
    buttons: [
      if (onRemove != null)
        _CardButton(
          icon: AppIcons.close,
          tooltip: context.l10n.removeFromWorkspace,
          onPressed: onRemove!,
        ),
    ],
  );
}

class LibraryAppCard extends StatelessWidget {
  const LibraryAppCard({
    super.key,
    required this.bot,
    required this.subtitle,
    this.onTap,
    this.onRemove,
    this.onConnect,
    this.connected = true,
  });
  final Bot bot;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  /// Signs the caller's own account in to an app each person connects;
  /// null for an app everyone shares.
  final VoidCallback? onConnect;
  final bool connected;

  @override
  Widget build(BuildContext context) => LibraryCard(
    title: bot.name,
    leading: BotAvatar(bot: bot, size: _pictureSize),
    subtitle: subtitle,
    dot: connected
        ? AppColors.successOf(context)
        : AppColors.warningOf(context),
    onTap: onTap,
    buttons: [
      if (onConnect != null)
        _CardButton(
          icon: connected ? AppIcons.refreshCw : AppIcons.logIn,
          color: connected ? null : AppColors.warningOf(context),
          tooltip: connected
              ? context.l10n.reconnectYourAccount
              : context.l10n.connectYourAccount,
          onPressed: onConnect!,
        ),
      if (onRemove != null)
        _CardButton(
          icon: AppIcons.close,
          tooltip: context.l10n.removeFromWorkspace,
          onPressed: onRemove!,
        ),
    ],
  );
}

/// Opens "Add an app": an MCP server from the catalog or by its address,
/// with each person's sign-in right after when it needs one.
class AddAppTile extends StatelessWidget {
  const AddAppTile({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LibraryCard(
    icon: AppIcons.link,
    title: context.l10n.addAnApp,
    subtitle: context.l10n.mcpServerWithSignIn,
    onTap: onTap,
  );
}

/// A tile that opens a picker of candidate bots (not yet in the workspace) and
/// adds the selected one.
class AddBotTile extends StatelessWidget {
  const AddBotTile({
    super.key,
    required this.label,
    required this.icon,
    required this.candidates,
    required this.onAdd,
  });
  final String label;
  final IconData icon;
  final List<Bot> candidates;
  final ValueChanged<Bot> onAdd;

  Future<void> _pick(BuildContext context) async {
    if (candidates.isEmpty) {
      return showAppDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.nothingToAdd),
          content: Text(context.l10n.noBotsOfThisTypeAre),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.data('OK')),
            ),
          ],
        ),
      );
    }
    final picked = await showAppPicker<Bot>(
      context: context,
      anchor: context,
      showDragHandle: false,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 420,
          child: Column(
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: Text(
                  context.l10n.add3(label),
                  style: TextStyle(
                    fontSize: context.text.lead,
                    fontWeight: context.weight(700),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: candidates.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => _Candidate(candidates[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onAdd(picked);
  }

  @override
  Widget build(BuildContext context) => LibraryCard(
    icon: icon,
    title: label,
    onTap: () => _pick(context),
    buttons: [Icon(AppIcons.plus, size: context.iconSize(18))],
  );
}

class _Candidate extends StatelessWidget {
  const _Candidate(this.bot);
  final Bot bot;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: BotAvatar(bot: bot, size: 32),
    title: Text(bot.name, style: TextStyle(fontSize: context.text.label)),
    subtitle: Text(
      '${bot.kind} · ${bot.vmType}',
      style: TextStyle(fontSize: context.text.small),
    ),
    trailing: const Icon(AppIcons.plus),
    onTap: () => Navigator.pop(context, bot),
  );
}
