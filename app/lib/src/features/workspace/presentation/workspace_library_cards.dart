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
import '../../../shared/widgets/bot_avatar.dart';
import 'workspace_screen.dart';

class LibraryRoomCard extends StatelessWidget {
  const LibraryRoomCard({
    required this.name,
    required this.index,
    required this.selected,
    required this.onTap,
    this.dependencies,
    this.spaceId = '',
  });
  final String name;
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final AppDependencies? dependencies;
  final String spaceId;
  @override
  Widget build(BuildContext context) {
    final hall = name == hallRoom;
    final corners = ThemeChrome.cardCorners(context);
    final well = context.corners(AppShape.control);
    return Material(
      color: ThemeChrome.cardFillColor(context, selected: selected),
      shape: context.style.shapeOf(corners),
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(corners),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Theme.of(context).colorScheme.primary,
                      Theme.of(context).colorScheme.tertiary,
                    ],
                  ),
                  shape: context.style.shapeOf(well),
                ),
                child: Center(
                  child: hall
                      ? Icon(
                          AppIcons.feed,
                          color: Colors.white,
                          size: context.iconSize(19),
                        )
                      : Text(
                          name.characters.first.toUpperCase(),
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: context.weight(700),
                          ),
                        ),
                ),
              ),
              SizedBox(width: context.space(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                      ),
                    ),
                    SizedBox(height: context.space(3)),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.successOf(context),
                            shape: BoxShape.circle,
                          ),
                        ),
                        SizedBox(width: context.space(5)),
                        Expanded(
                          child: Text(
                            hall
                                ? context.l10n.workspaceFeedLiveNow
                                : context.l10n.activeNew(4 + index * 3, 12 + index),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.text.small,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.l10n.roomProfile,
                onPressed: () => openEntityProfile(
                  context,
                  'Rooms',
                  name,
                  dependencies,
                  spaceId,
                ),
                icon: Icon(AppIcons.info, size: context.iconSize(17)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LibraryListCard extends StatelessWidget {
  const LibraryListCard({
    required this.label,
    required this.icon,
    required this.kind,
    required this.index,
    this.subtitle,
    this.dependencies,
  });
  final String label;
  final IconData icon;
  final int kind, index;
  final String? subtitle;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) {
    final corners = ThemeChrome.cardCorners(context);
    final well = context.corners(AppShape.control);
    return Material(
    color: ThemeChrome.cardFillColor(context),
    shape: context.style.shapeOf(corners),
    child: InkWell(
      onTap: kind == 1 || kind == 2
          ? () => openEntityProfile(
              context,
              kind == 1 ? 'Agents' : 'Apps',
              label,
              dependencies,
            )
          : null,
      customBorder: context.style.shapeOf(corners),
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 9)),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: ShapeDecoration(
                color: context.surfaceColor(SurfaceRole.inset),
                shape: context.style.shapeOf(well),
              ),
              child: Icon(icon, size: context.iconSize(17)),
            ),
            SizedBox(width: context.space(9)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                    ),
                  ),
                  SizedBox(height: context.space(2)),
                  Text(
                    subtitle ??
                        (kind == 1
                            ? (index == 0
                                  ? appL10n.data('Running · 4 tasks')
                                  : appL10n.data('Ready to deploy'))
                            : kind == 7
                            ? '${index + 1}:${20 + index * 7} · voice note'
                            : kind == 3
                            ? '${2 + index * 3} pages · edited today'
                            : appL10n.data('Saved in this workspace')),
                    style: TextStyle(
                      fontSize: context.text.small,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () {},
              icon: Icon(AppIcons.moreHorizontal, size: context.iconSize(17)),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class LibraryBotCard extends StatelessWidget {
  const LibraryBotCard({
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
  Widget build(BuildContext context) {
    final corners = ThemeChrome.cardCorners(context);
    return Material(
      color: ThemeChrome.cardFillColor(context),
      shape: context.style.shapeOf(corners),
      child: InkWell(
        onTap: () => openEntityProfile(
          context,
          'Agents',
          bot.name,
          dependencies,
          spaceId,
        ),
        customBorder: context.style.shapeOf(corners),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            children: [
              BotAvatar(
                bot: bot,
                radius: 18,
              ),
              SizedBox(width: context.space(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bot.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                      ),
                    ),
                    SizedBox(height: context.space(3)),
                    Text(
                      '${bot.kind} · ${bot.vmType} · ${bot.status}',
                      style: TextStyle(
                        fontSize: context.text.small,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.l10n.removeFromWorkspace,
                  onPressed: onRemove,
                  icon: Icon(AppIcons.close, size: context.iconSize(17)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tile that opens a picker of candidate bots (not yet in the workspace) and
/// adds the selected one.
/// Opens "Add an app": an MCP server from the catalog or by its address,
/// with each person's sign-in right after when it needs one.
class AddAppTile extends StatelessWidget {
  const AddAppTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final corners = ThemeChrome.cardCorners(context);
    final well = context.corners(AppShape.control);
    return Material(
      color: ThemeChrome.cardFillColor(context),
      shape: context.style.shapeOf(corners),
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(corners),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(
                  color: context.surfaceColor(SurfaceRole.inset),
                  shape: context.style.shapeOf(well),
                ),
                child: Icon(
                  AppIcons.link,
                  size: context.iconSize(19),
                  color: scheme.primary,
                ),
              ),
              SizedBox(width: context.space(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.addAnApp,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                      ),
                    ),
                    SizedBox(height: context.space(2)),
                    Text(
                      context.l10n.mcpServerWithSignIn,
                      style: TextStyle(fontSize: context.text.small),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddBotTile extends StatelessWidget {
  const AddBotTile({
    required this.label,
    required this.icon,
    required this.candidates,
    required this.onAdd,
    this.userId = '',
  });
  final String label;
  final IconData icon;
  final List<Bot> candidates;
  final ValueChanged<Bot> onAdd;
  final String userId;

  void _pick(BuildContext context) {
    if (candidates.isEmpty) {
      showAppDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.nothingToAdd),
          content: Text(
            context.l10n.noBotsOfThisTypeAre,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(appL10n.data('OK')),
            ),
          ],
        ),
      );
      return;
    }
    showAppPicker<Bot>(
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
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final b = candidates[i];
                    return ListTile(
                      leading: BotAvatar(
                        bot: b,
                        radius: 16,
                      ),
                      title: Text(b.name, style: TextStyle(fontSize: context.text.label)),
                      subtitle: Text(
                        '${b.kind} · ${b.vmType}',
                        style: TextStyle(fontSize: context.text.small),
                      ),
                      trailing: const Icon(AppIcons.plus),
                      onTap: () => Navigator.pop(context, b),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((b) {
      if (b != null) onAdd(b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final corners = ThemeChrome.cardCorners(context);
    final well = context.corners(AppShape.control);
    return Material(
      color: ThemeChrome.cardFillColor(context),
      shape: context.style.shapeOf(corners),
      child: InkWell(
        onTap: () => _pick(context),
        customBorder: context.style.shapeOf(corners),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .14),
                  shape: context.style.shapeOf(well),
                ),
                child:
                    Icon(icon, size: context.iconSize(19), color: AppColors.primaryOf(context)),
              ),
              SizedBox(width: context.space(9)),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: context.text.small,
                    fontWeight: context.weight(700),
                  ),
                ),
              ),
              Icon(AppIcons.plus, size: context.iconSize(18)),
            ],
          ),
        ),
      ),
    );
  }
}

class LibraryToolCard extends StatelessWidget {
  const LibraryToolCard({
    required this.label,
    required this.icon,
    this.bot,
    this.subtitle,
    this.onTap,
    this.onRemove,
    this.onConnect,
    this.connected = true,
    this.dependencies,
    this.spaceId = '',
  });
  final String label;
  final IconData icon;
  final Bot? bot;
  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  /// Signs the caller's own account in to an app each person connects;
  /// null for an app everyone shares.
  final VoidCallback? onConnect;
  final bool connected;
  final AppDependencies? dependencies;
  final String spaceId;
  @override
  Widget build(BuildContext context) {
    final corners = ThemeChrome.cardCorners(context);
    final well = context.corners(AppShape.control);
    return Material(
    color: ThemeChrome.cardFillColor(context),
    shape: context.style.shapeOf(corners),
    child: InkWell(
      onTap:
          onTap ??
          () =>
              openEntityProfile(context, 'Apps', label, dependencies, spaceId),
      customBorder: context.style.shapeOf(corners),
      child: Padding(
        padding: context.insets(const EdgeInsets.all(10)),
        child: Row(
          children: [
            if (bot != null)
              BotAvatar(
                bot: bot!,
                radius: 18,
              )
            else
              Container(
                width: 36,
                height: 36,
                decoration: ShapeDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .14),
                  shape: context.style.shapeOf(well),
                ),
                child: Icon(icon, size: context.iconSize(19), color: AppColors.primaryOf(context)),
              ),
            SizedBox(width: context.space(9)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                    ),
                  ),
                  SizedBox(height: context.space(3)),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: connected
                              ? AppColors.successOf(context)
                              : AppColors.warningOf(context),
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: context.space(5)),
                      Expanded(
                        child: Text(
                          subtitle ?? context.l10n.connected,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.small,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (onConnect != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: connected
                    ? context.l10n.reconnectYourAccount
                    : context.l10n.connectYourAccount,
                onPressed: onConnect,
                icon: Icon(
                  connected ? AppIcons.refreshCw : AppIcons.logIn,
                  size: context.iconSize(17),
                  color: connected ? null : AppColors.warningOf(context),
                ),
              ),
            if (onRemove != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.l10n.removeFromWorkspace,
                onPressed: onRemove,
                icon: Icon(AppIcons.close, size: context.iconSize(17)),
              ),
          ],
        ),
      ),
    ),
    );
  }
}
