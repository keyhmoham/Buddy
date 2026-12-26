import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_spacing.dart';
import '../../design/tokens/app_surfaces.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/widgets/app_dialog.dart';
import '../../design/widgets/app_sheet.dart';
import '../../design/widgets/avatar_face.dart';
import '../../design/widgets/halo_avatar.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/skeleton.dart';
import '../../design/widgets/sky_backdrop.dart';
import '../../design/widgets/sky_ui.dart';
import '../../design/widgets/soft_search_field.dart';
import '../../domain/models/space.dart';
import '../app_dependencies.dart';
import '../../design/widgets/corner_clip.dart';

/// Workspace switcher dialog/sheet with a searchable grid of the user's real
/// spaces. [dependencies] lists and creates spaces through the backend.
/// With [onOpenFeed] the grid starts with a Home tile that opens the feed.
/// With [embedded] it fills a home-shell tab (no close control).
/// With [inBottomSheet] (or under [AppSheetScope]) the body stays transparent
/// so the host sheet paints the glass.
/// With [dense] tiles and type shrink for a narrow desktop rail.
///
/// Visual language: celestial "sky portals" — soft atmospheric glow, a docked
/// current workspace, and luminous portal tiles with name-hashed accents.
class WorkspacePicker extends StatefulWidget {
  const WorkspacePicker({
    super.key,
    required this.current,
    required this.onPick,
    this.onOpenFeed,
    this.feedSelected = false,
    this.dependencies,
    this.onSettings,
    this.embedded = false,
    this.inBottomSheet = false,
    this.dense = false,
  });
  final String current;

  /// [spaceId] is set when the tile is a known project (preferred for loading).
  final void Function(String name, {String spaceId}) onPick;
  final VoidCallback? onOpenFeed;

  /// The feed is open now: its tile is the selected one.
  final bool feedSelected;
  final AppDependencies? dependencies;
  final void Function(Workspace space)? onSettings;

  /// Home-shell tab: no close, fills its parent.
  final bool embedded;

  /// Body stays clear; [showAppSheet] owns the frosted chrome.
  final bool inBottomSheet;

  /// Compact chrome for a desktop side rail; leave false on mobile.
  final bool dense;
  @override
  State<WorkspacePicker> createState() => _WorkspacePickerState();
}

class _WorkspacePickerState extends State<WorkspacePicker> {
  String query = '';
  List<Workspace> spaces = [];
  final Map<String, int> _roomCounts = {};
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final deps = widget.dependencies;
    if (deps == null) return;
    setState(() => loading = true);
    try {
      final list = await deps.service.fetchSpaces();
      final counts = <String, int>{};
      for (final sp in list) {
        try {
          final rooms = await deps.service.fetchRoomsForSpace(sp.id);
          counts[sp.name] = rooms.length;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        spaces = list;
        _roomCounts.addAll(counts);
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  /// The picture of the workspace called [name], if it has one.
  ImageProvider? _avatarOf(String name) {
    final deps = widget.dependencies;
    if (deps == null) return null;
    for (final sp in spaces) {
      if (sp.name == name) return deps.service.avatarImage(sp.avatar);
    }
    return null;
  }

  List<String> get _names {
    final filtered = spaces
        .map((s) => s.name)
        .where((e) => e.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return filtered;
  }

  Future<void> _create() async {
    final deps = widget.dependencies;
    if (deps == null) return;
    final created = await promptCreateWorkspace(context, deps);
    if (created == null || !mounted) return;
    setState(() => spaces = [...spaces, created]);
    widget.onPick(created.name, spaceId: created.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
    final embedded = widget.embedded;
    final inSheet = widget.inBottomSheet || AppSheetScope.inSheetOf(context);
    final dense = widget.dense;
    final names = _names;
    final showFeed = _showFeed;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final pad = dense
        ? AppSpacing.sm
        : (embedded || inSheet ? AppSpacing.md : AppSpacing.xl - 2);

    // Sheet / floating panel / embedded rail paint the frost; keep clear.
    final body = Material(
      color: Colors.transparent,
      child: SizedBox(
        width: embedded ? null : 780,
        child: ConstrainedBox(
          constraints: embedded
              ? const BoxConstraints.expand()
              : BoxConstraints(maxHeight: compact ? double.infinity : 640),
          child: Stack(
            children: [
              if (ThemeChrome.paintsAtmosphere(context))
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: SkyAtmospherePainter.of(scheme),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  mainAxisSize: embedded || inSheet
                      ? MainAxisSize.max
                      : MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkySectionHeader(
                      icon: embedded
                          ? AppIcons.boxes
                          : AppIcons.rocket,
                      title: embedded
                          ? context.l10n.spaces
                          : context.l10n.switchWorkspace,
                      subtitle: embedded
                          ? context.l10n.openAWorkspaceOrStartA
                          : context.l10n.driftBetweenRoomsDesksAndFeeds,
                      dense: dense,
                      onClose: embedded ? null : () => Navigator.pop(context),
                    ),
                    SizedBox(height: dense ? context.space(AppSpacing.sm) : context.space(AppSpacing.md)),
                    if (!dense) ...[
                      _DockedHere(
                        feedSelected: widget.feedSelected,
                        currentName: widget.current,
                        avatar: widget.feedSelected
                            ? null
                            : _avatarOf(widget.current),
                        roomCount: widget.feedSelected
                            ? null
                            : _roomCountFor(widget.current),
                        onOpenFeed: widget.onOpenFeed,
                        onOpenCurrent:
                            widget.feedSelected || widget.current.isEmpty
                            ? null
                            : () {
                                var id = '';
                                for (final s in spaces) {
                                  if (s.name == widget.current) {
                                    id = s.id;
                                    break;
                                  }
                                }
                                widget.onPick(widget.current, spaceId: id);
                              },
                      ),
                      SizedBox(height: context.space(AppSpacing.md)),
                    ],
                    SoftSearchField(
                      dense: dense,
                      autofocus: !embedded,
                      hintText: context.l10n.searchWorkspaces,
                      onChanged: (v) => setState(() => query = v),
                    ),
                    SizedBox(height: dense ? context.space(AppSpacing.sm) : context.space(AppSpacing.md)),
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, gridBox) {
                          final tileExtent = dense ? 126.0 : 168.0;
                          final maxCols = embedded ? 6 : 3;
                          final cols = math.max(
                            1,
                            (gridBox.maxWidth / (dense ? 132 : 176))
                                .floor()
                                .clamp(1, maxCols),
                          );
                          if (loading) {
                            return SkeletonGrid(
                              maxCrossAxisExtent: 220,
                              mainAxisExtent: tileExtent,
                            );
                          }
                          final count = names.length + 1 + (showFeed ? 1 : 0);
                          return GridView.builder(
                            shrinkWrap: !embedded,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  mainAxisSpacing: dense ? 10 : 14,
                                  crossAxisSpacing: dense ? 10 : 14,
                                  mainAxisExtent: tileExtent,
                                ),
                            itemCount: count,
                            itemBuilder: (context, i) {
                              Widget tile;
                              var stagger = i;
                              if (showFeed) {
                                if (i == 0) {
                                  tile = _PortalTile(
                                    dense: dense,
                                    selected: widget.feedSelected,
                                    accent: scheme.primary,
                                    title: context.l10n.home,
                                    subtitle: context.l10n.yourFeed,
                                    icon: AppIcons.house,
                                    onTap: widget.onOpenFeed!,
                                  );
                                  return StaggerIn(
                                    index: 0,
                                    reduceMotion: reduceMotion,
                                    child: tile,
                                  );
                                }
                                i -= 1;
                              }
                              if (i == names.length) {
                                tile = _NewPortalTile(
                                  dense: dense,
                                  onTap: _create,
                                );
                                return StaggerIn(
                                  index: stagger,
                                  reduceMotion: reduceMotion,
                                  child: tile,
                                );
                              }
                              final name = names[i];
                              final selected =
                                  !widget.feedSelected &&
                                  name == widget.current;
                              final space = spaces.firstWhere(
                                (s) => s.name == name,
                                orElse: () =>
                                    Workspace(id: '', ownerId: '', name: name),
                              );
                              final accent = portalAccentFor(
                                name,
                                scheme,
                                context,
                              );
                              tile = _PortalTile(
                                dense: dense,
                                selected: selected,
                                accent: accent,
                                title: name,
                                subtitle: '${_roomCountFor(name)} rooms',
                                avatar: _avatarOf(name),
                                initials: name
                                    .substring(0, math.min(2, name.length))
                                    .toUpperCase(),
                                onTap: () =>
                                    widget.onPick(name, spaceId: space.id),
                                onSettings:
                                    widget.onSettings != null &&
                                        space.id.isNotEmpty
                                    ? () => widget.onSettings!(space)
                                    : null,
                                settingsTooltip: context.l10n.settingsFor(name),
                              );
                              return StaggerIn(
                                index: stagger,
                                reduceMotion: reduceMotion,
                                child: tile,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (embedded || inSheet) return body;
    return SafeArea(child: Center(child: body));
  }

  int _roomCountFor(String name) => _roomCounts[name] ?? 0;

  bool get _showFeed {
    if (widget.onOpenFeed == null) return false;
    final q = query.trim().toLowerCase();
    return q.isEmpty || context.l10n.homeFeed.contains(q);
  }
}

/// Slim "you're here" dock — current workspace or Home, with a halo ring.
class _DockedHere extends StatelessWidget {
  const _DockedHere({
    required this.feedSelected,
    required this.currentName,
    this.avatar,
    this.roomCount,
    this.onOpenFeed,
    this.onOpenCurrent,
  });

  final bool feedSelected;
  final String currentName;
  final ImageProvider? avatar;
  final int? roomCount;
  final VoidCallback? onOpenFeed;
  final VoidCallback? onOpenCurrent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isHome = feedSelected || currentName.isEmpty;
    final title = isHome ? context.l10n.home : currentName;
    final subtitle = isHome
        ? context.l10n.yourFeed
        : context.l10n.roomsYouReHere(roomCount ?? 0);
    final accent = isHome
        ? scheme.primary
        : portalAccentFor(title, scheme, context);
    final onTap = isHome ? onOpenFeed : onOpenCurrent;

    const faceSize = 40.0;
    final faceCorners = context.avatarBorderRadius(faceSize);
    final avatarCore = HaloRing(
      accent: accent,
      borderRadius: faceCorners,
      child: isHome
          ? AvatarFace(
              size: faceSize,
              borderRadius: faceCorners,
              backgroundColor: accent.withValues(alpha: .2),
              child: Icon(AppIcons.house, color: accent),
            )
          : AvatarFace(
              size: faceSize,
              borderRadius: faceCorners,
              backgroundColor: accent.withValues(alpha: .18),
              foregroundImage: avatar,
              onImageError: avatar == null ? null : (_, __) {},
              child: Text(
                title.substring(0, math.min(2, title.length)).toUpperCase(),
                style: TextStyle(
                  fontWeight: context.weight(700),
                  fontSize: context.text.label,
                  color: accent,
                ),
              ),
            ),
    );

    final tileCorners = ThemeChrome.cardCorners(context);
    final ringOuter = context.avatarBorderRadius(56);
    final ringInner = context.avatarBorderRadius(48);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(tileCorners),
        child: Ink(
          decoration: ShapeDecoration(
            shape: context.style.shapeOf(tileCorners, side: BorderSide(color: accent.withValues(alpha: .35))),
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [
                accent.withValues(alpha: .18),
                scheme.surfaceContainerHighest.withValues(alpha: .35),
              ],
            ),
          ),
          child: Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 12, 14, 12)),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: ShapeDecoration(
                          shape: context.style.shapeOf(ringOuter, side: BorderSide(
                            color: accent.withValues(alpha: .2),
                            width: 1.5,
                          )),
                        ),
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: ShapeDecoration(
                          shape: context.style.shapeOf(ringInner, side: BorderSide.none),
                          color: null,
                          gradient: SweepGradient(
                                  colors: [
                                    accent,
                                    accent.withValues(alpha: .25),
                                    AppColors.cyanOf(
                                      context,
                                    ).withValues(alpha: .8),
                                    accent,
                                  ],
                                ),
                        ),
                        padding: context.insets(const EdgeInsets.all(2.5)),
                        child: CornerClip(
                          corners: faceCorners,
                          child: ColoredBox(
                            color: scheme.surface,
                            child: avatarCore,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inlineText(context, 'Now', 'اکنون'),
                        style: SectionTitle.styleOf(context, color: accent),
                      ),
                      SizedBox(height: context.space(2)),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: context.weight(700),
                          fontSize: context.text.body,
                          letterSpacing: -.2,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.text.small,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  AppIcons.arrowUpRight,
                  size: context.iconSize(18),
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A luminous workspace (or Home) portal tile.
class _PortalTile extends StatelessWidget {
  const _PortalTile({
    required this.dense,
    required this.selected,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.avatar,
    this.initials,
    this.icon,
    this.onSettings,
    this.settingsTooltip,
  });

  final bool dense;
  final bool selected;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final ImageProvider? avatar;
  final String? initials;
  final IconData? icon;
  final VoidCallback? onSettings;
  final String? settingsTooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final corners = ThemeChrome.cardCorners(context);
    final avatarR = dense ? 18.0 : 22.0;
    final glowCorners = context.avatarBorderRadius(72);
    final atmospheric = ThemeChrome.paintsAtmosphere(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(corners),
        child: AnimatedContainer(
          duration: context.motion(220),
          curve: context.motionCurve,
          padding: context.insets(EdgeInsets.all(dense ? 12 : 16)),
          decoration: atmospheric
              ? ShapeDecoration(
                  shape: context.style.shapeOf(corners, side: BorderSide(
                    color: selected
                        ? accent.withValues(alpha: .85)
                        : AppSurfaces.cardBorder(scheme),
                    width: selected ? 1.6 : 1,
                  )),
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: selected
                        ? [
                            accent.withValues(alpha: .18),
                            ThemeRoles.selectedFill(context),
                          ]
                        : [
                            scheme.surfaceContainerHighest.withValues(
                              alpha: .55,
                            ),
                            accent.withValues(alpha: .08),
                          ],
                  ),
                  shadows: selected
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: .28),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                )
              : ShapeDecoration(
                  shape: context.style.shapeOf(corners, side: BorderSide(
                    color: selected ? scheme.outline : scheme.outlineVariant,
                  )),
                  color: selected
                      ? scheme.surfaceContainerHigh
                      : scheme.surfaceContainer,
                ),
          child: Stack(
            children: [
              if (atmospheric)
                Positioned(
                  right: -18,
                  top: -22,
                  child: IgnorePointer(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: ShapeDecoration(
                        shape: context.style.shapeOf(glowCorners),
                        gradient: RadialGradient(
                          colors: [
                            accent.withValues(alpha: selected ? .28 : .12),
                            accent.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Builder(
                        builder: (context) {
                          final size = avatarR * 2;
                          final faceCorners = context.avatarBorderRadius(size);
                          return HaloRing(
                            accent: accent,
                            borderRadius: faceCorners,
                            child: AvatarFace(
                              size: size,
                              borderRadius: faceCorners,
                              backgroundColor: scheme.surface,
                              foregroundImage: avatar,
                              onImageError: avatar == null ? null : (_, __) {},
                              child: icon != null
                                  ? Icon(
                                      icon,
                                      color: accent,
                                      size: context.iconSize(dense ? 18 : 22),
                                    )
                                  : Text(
                                      initials ?? '?',
                                      style: TextStyle(
                                        fontWeight: context.weight(700),
                                        fontSize: dense ? context.text.small : context.text.label,
                                        color: accent,
                                      ),
                                    ),
                            ),
                          );
                        },
                      ),
                      const Spacer(),
                      if (selected)
                        Icon(
                          AppIcons.circleCheck,
                          size: context.iconSize(dense ? 16 : 18),
                          color: accent,
                        ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: context.weight(700),
                      fontSize: dense ? context.text.small : context.text.body,
                      letterSpacing: -.2,
                    ),
                  ),
                  SizedBox(height: context.space(3)),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: dense ? context.text.small : context.text.small,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (onSettings != null)
                Positioned(
                  top: -4,
                  right: -4,
                  child: IconButton(
                    tooltip: settingsTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: onSettings,
                    icon: Icon(
                      AppIcons.settings,
                      size: context.iconSize(dense ? 15 : 17),
                      color: scheme.onSurfaceVariant,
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

/// Dashed "open a new portal" tile.
class _NewPortalTile extends StatelessWidget {
  const _NewPortalTile({required this.dense, required this.onTap});
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final corners = ThemeChrome.cardCorners(context);
    final iconSize = dense ? 36.0 : 44.0;
    final iconCorners = context.avatarBorderRadius(iconSize);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(corners),
        child: CustomPaint(
          painter: _DashedRRectPainter(
            color: scheme.outlineVariant.withValues(alpha: .85),
            borderRadius: corners,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: ShapeDecoration(
                    shape: context.style.shapeOf(iconCorners),
                    color: scheme.primary.withValues(alpha: .12),
                  ),
                  child: Icon(
                    AppIcons.plus,
                    color: scheme.primary,
                    size: context.iconSize(dense ? 20 : 24),
                  ),
                ),
                SizedBox(height: dense ? context.space(8) : context.space(10)),
                Text(
                  context.l10n.newWorkspace,
                  style: TextStyle(
                    fontWeight: context.weight(700),
                    fontSize: dense ? context.text.small : context.text.label,
                    letterSpacing: -.15,
                  ),
                ),
                SizedBox(height: context.space(2)),
                Text(
                  context.l10n.openAPortal,
                  style: TextStyle(
                    fontSize: dense ? context.text.small : context.text.small,
                    color: scheme.onSurfaceVariant,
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

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.borderRadius});
  final Color color;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = borderRadius.toRRect(
      Rect.fromLTWH(1, 1, size.width - 2, size.height - 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 6.0;
      const gap = 5.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color || old.borderRadius != borderRadius;
}

/// Asks for a workspace name and creates it — the same flow as the
/// switcher's **New workspace** tile. Returns null if cancelled or create
/// failed (failure shows a snackbar).
Future<Workspace?> promptCreateWorkspace(
  BuildContext context,
  AppDependencies dependencies,
) async {
  final name = await showAppDialog<String>(
    context: context,
    builder: (_) => const _CreateWorkspaceDialog(),
  );
  if (name == null || name.trim().isEmpty || !context.mounted) return null;
  try {
    return await dependencies.service.createSpace(name.trim(), '');
  } catch (e) {
    if (!context.mounted) return null;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.createFailed(e))));
    return null;
  }
}

class _CreateWorkspaceDialog extends StatefulWidget {
  const _CreateWorkspaceDialog();
  @override
  State<_CreateWorkspaceDialog> createState() => _CreateWorkspaceDialogState();
}

class _CreateWorkspaceDialogState extends State<_CreateWorkspaceDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.newWorkspace),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
          },
          decoration: InputDecoration(labelText: context.l10n.workspaceName),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final v = controller.text.trim();
            if (v.isNotEmpty) Navigator.pop(context, v);
          },
          child: Text(context.l10n.create),
        ),
      ],
    );
  }
}
