import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_surfaces.dart';
import '../../design/tokens/app_text.dart';
import '../../design/tokens/buddy_tokens.dart';
import '../../design/theme/halo_ring_cache.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/avatar_face.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/halo_avatar.dart';
import '../../design/widgets/app_menu.dart';
import '../../design/tokens/control_recipe.dart';
import 'floating_app_bar_layout.dart';

/// Icon buttons inside the short pill: the theme's 48px target would force
/// the bar taller than the avatar. Shape / ink follow the active pack.
ButtonStyle _barIconStyle(BuildContext context) => context.barIconButtonStyle(
  iconSize: (BuddyTokens.maybeOf(context)?.language.iconSize ?? 22) - 4,
);

/// Shared floating top app bar of the workspace and the feed: a long glass
/// pill over the page. BUDDY sits in the middle. On the right: the widgets /
/// windows library, and on wide screens the account avatar beside it. Phones
/// hide the avatar (profile lives in Home's You tab). On the workspace the
/// left edge is a Home pill that returns to the chats list. On the feed the
/// left edge holds the notifications. Hosts overlay this bar and use
/// [FloatingAppBarLayout.contentInset] so content starts clear of it.
/// Optional callbacks hide the corresponding controls.
class WorkspaceHeader extends StatelessWidget {
  /// The account button's label (its tooltip and what a screen reader says).
  static const profileTooltip = 'Your profile';

  const WorkspaceHeader({
    super.key,
    required this.compact,
    this.feed = false,
    this.room,
    this.onOpenNotifications,
    this.unreadNotifications = 0,
    this.onBackToFeed,
    this.onGoHome,
    this.onOpenAdmin,
    this.onOpenProfile,
    this.onOpenWidgetsLibrary,
    this.onOpenLibrary,
    this.onOpenSpaceFeed,
    this.menuActions = const [],
    this.handle = '',
    this.accountId = '',
    this.avatar,
    this.anchored = false,
  });

  final String? room;
  final bool compact;

  /// Shown on the feed: the left edge holds the notifications instead.
  final bool feed;

  /// Opens the notifications (on the feed), badged with [unreadNotifications].
  final VoidCallback? onOpenNotifications;
  final int unreadNotifications;
  final String handle;

  /// Signed-in account id — binds the avatar ring in [HaloRingCache].
  final String accountId;

  /// The signed-in account's picture, shown over its initial (desktop only).
  final ImageProvider? avatar;

  /// Pops back to the search feed (Home); must not push or replace Home.
  final VoidCallback? onBackToFeed;
  final VoidCallback? onGoHome;
  final VoidCallback? onOpenAdmin;

  /// Opens the profile menu. Shown only on wide screens; phones use You.
  final void Function(BuildContext anchor)? onOpenProfile;

  /// Opens the widgets / windows library (sheet on phones, modal on desktop).
  final VoidCallback? onOpenWidgetsLibrary;

  /// Opens the rooms, agents and apps library as a floating card.
  final VoidCallback? onOpenLibrary;

  /// Opens the space feed when the desktop layout cannot dock it as a pane.
  final VoidCallback? onOpenSpaceFeed;

  /// Rows of the 3-dot menu at the bar's end (a room's threads, work and
  /// routines). Empty: no menu.
  final List<MenuAction> menuActions;

  /// Full-width Material bar. Desktop pages use this instead of the floating pill.
  final bool anchored;

  @override
  Widget build(BuildContext context) {
    if (anchored && !compact) {
      return _AnchoredWorkspaceBar(
        title: feed ? context.l10n.home : (room ?? appL10n.data('Workspace')),
        room: room,
        onOpenNotifications: onOpenNotifications,
        unreadNotifications: unreadNotifications,
        onBackToFeed: onBackToFeed,
        onGoHome: onGoHome,
        onOpenAdmin: onOpenAdmin,
        onOpenProfile: onOpenProfile,
        onOpenWidgetsLibrary: onOpenWidgetsLibrary,
        onOpenLibrary: onOpenLibrary,
        onOpenSpaceFeed: onOpenSpaceFeed,
        menuActions: menuActions,
        handle: handle,
        accountId: accountId,
        avatar: avatar,
      );
    }
    final header = context.panelHeaderRecipe;
    final radius = header.shape == ShapeKind.stadium
        ? BorderRadius.circular(FloatingAppBarLayout.height)
        : header.borderRadius;
    final shape = RoundedRectangleBorder(borderRadius: radius);
    final iconStyle = _barIconStyle(context);
    // Material paints elevation shadows that follow [shape], so pack radii
    // apply to the floating bar's shadow — not only its glass fill.
    final atmospheric = ThemeChrome.paintsAtmosphere(context);
    Widget island(Widget child, {double minWidth = 0}) => Material(
      color: Colors.transparent,
      elevation: atmospheric
          ? math.max(header.elevation, 6)
          : header.elevation.clamp(0, 1).toDouble(),
      shadowColor: Colors.black.withValues(alpha: atmospheric ? .35 : .12),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: GlassSurface(
        alpha: AppSurfaces.cardAlphaOf(context),
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: radius,
        border: !atmospheric,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: minWidth,
            minHeight: FloatingAppBarLayout.height,
            maxHeight: FloatingAppBarLayout.height,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8),
            child: Center(widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      ),
    );
    // Telegram-style islands: the start controls, the title and the end
    // controls each float in a glass capsule of their own, with the page
    // showing through between them, instead of one long pill.
    final startItems = <Widget>[
      if (feed && onOpenNotifications != null)
        IconButton(
          style: iconStyle,
          tooltip: context.l10n.notifications,
          onPressed: onOpenNotifications,
          icon: Badge(
            isLabelVisible: unreadNotifications > 0,
            label: Text(
              unreadNotifications > 99 ? '99+' : '$unreadNotifications',
            ),
            child: const Icon(AppIcons.bell),
          ),
        )
      else if (onBackToFeed != null)
        // A round back button, like the other chats' back arrow.
        IconButton(
          style: iconStyle,
          tooltip: context.l10n.home,
          onPressed: onBackToFeed,
          icon: const Icon(AppIcons.chevronBack),
        ),
      if (onOpenLibrary != null)
        IconButton(
          style: iconStyle,
          tooltip: context.l10n.libraryLabel,
          onPressed: onOpenLibrary,
          icon: const Icon(AppIcons.menu),
        ),
      // Room path (hall shortcut + room title) is desktop-only;
      // on phones the Desk / Feed|Chat tabs already cover
      // navigation.
      if (room != null && !compact) ...[
        const SizedBox(width: 4),
        const Icon(AppIcons.chevronForward, size: 18),
        if (onGoHome != null)
          IconButton(
            style: iconStyle,
            onPressed: onGoHome,
            tooltip: context.l10n.workspaceHome,
            icon: const Icon(AppIcons.house),
          ),
        Flexible(
          child: Text(
            room!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: AppText.label, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ];
    final endItems = <Widget>[
      if (!compact && onOpenAdmin != null) ...[
        IconButton.filledTonal(
          style: iconStyle,
          onPressed: onOpenAdmin,
          icon: const Icon(AppIcons.layoutDashboard),
        ),
        const SizedBox(width: 6),
      ],
      if (!compact && onOpenSpaceFeed != null) ...[
        IconButton(
          style: iconStyle,
          tooltip: context.l10n.spaceFeed,
          onPressed: onOpenSpaceFeed,
          icon: const Icon(AppIcons.feed),
        ),
        const SizedBox(width: 4),
      ],
      if (onOpenWidgetsLibrary != null)
        IconButton(
          style: iconStyle,
          tooltip: context.l10n.widgetsWindows,
          onPressed: onOpenWidgetsLibrary,
          icon: const Icon(AppIcons.miniApps),
        ),
      if (menuActions.isNotEmpty)
        AppPopupMenuButton<MenuAction>(
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: const Icon(AppIcons.more),
          iconSize: 20,
          padding: EdgeInsets.zero,
          onSelected: (a) => a.onTap(),
          itemBuilder: (_) => [
            for (final a in menuActions)
              PopupMenuItem<MenuAction>(
                value: a,
                child: Row(
                  children: [
                    a.icon,
                    const SizedBox(width: 12),
                    Flexible(child: Text(a.label)),
                  ],
                ),
              ),
          ],
        ),
      if (!compact && onOpenProfile != null) ...[
        if (onOpenWidgetsLibrary != null) const SizedBox(width: 4),
        Builder(
          builder: (context) {
            final ar = FloatingAppBarLayout.avatarRadius;
            final size = ar * 2;
            final corners = context.avatarBorderRadius(size);
            final circular = corners.topLeft.x >= ar * .95;
            final face = AvatarFace(
              size: size,
              borderRadius: corners,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: .18),
              foregroundImage: avatar,
              onImageError: avatar == null ? null : (_, __) {},
              child: Text(
                handle.isEmpty ? 'ME' : handle[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: AppText.small,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            );
            return Tooltip(
              message: context.l10n.data(profileTooltip),
              child: InkWell(
                onTap: () => onOpenProfile!(context),
                customBorder: circular
                    ? const CircleBorder()
                    : RoundedRectangleBorder(borderRadius: corners),
                child: HaloRing(
                  pad: 1.8,
                  identity: HaloRingCache.person(accountId),
                  borderRadius: corners,
                  child: face,
                ),
              ),
            );
          },
        ),
      ],
    ];
    final centerItems = <Widget>[
      if (ThemeChrome.isKashi(context))
        // Phones showing a room title keep the Latin mark only.
        _KashiWordmark(persian: !(compact && room != null))
      else
        Text(
          'BUDDY',
          maxLines: 1,
          style: TextStyle(
            fontSize: compact ? 13.5 : 14.5,
            fontWeight: ThemeChrome.isPaper(context)
                ? FontWeight.w500
                : FontWeight.w700,
            letterSpacing: 1.4,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
    ];
    final bar = Row(
      children: [
        if (startItems.isNotEmpty)
          island(
            Row(mainAxisSize: MainAxisSize.min, children: startItems),
            minWidth: FloatingAppBarLayout.height,
          ),
        Expanded(
          child: Center(
            heightFactor: 1,
            child: island(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: centerItems,
                ),
              ),
            ),
          ),
        ),
        if (endItems.isNotEmpty)
          island(
            Row(mainAxisSize: MainAxisSize.min, children: endItems),
            minWidth: FloatingAppBarLayout.height,
          ),
      ],
    );
    return Padding(
      padding: FloatingAppBarLayout.margin(compact),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: compact
                ? double.infinity
                : FloatingAppBarLayout.desktopMaxWidth,
          ),
          child: bar,
        ),
      ),
    );
  }
}

/// A 64dp Material bar for desktop pages. Actions stay; the floating pill does not.
class _AnchoredWorkspaceBar extends StatelessWidget {
  const _AnchoredWorkspaceBar({
    required this.title,
    required this.room,
    required this.unreadNotifications,
    required this.handle,
    required this.accountId,
    this.onOpenNotifications,
    this.onBackToFeed,
    this.onGoHome,
    this.onOpenAdmin,
    this.onOpenProfile,
    this.onOpenWidgetsLibrary,
    this.onOpenLibrary,
    this.onOpenSpaceFeed,
    this.menuActions = const [],
    this.avatar,
  });

  final List<MenuAction> menuActions;
  final String title;
  final String? room;
  final int unreadNotifications;
  final String handle;
  final String accountId;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onBackToFeed;
  final VoidCallback? onGoHome;
  final VoidCallback? onOpenAdmin;
  final void Function(BuildContext anchor)? onOpenProfile;
  final VoidCallback? onOpenWidgetsLibrary;
  final VoidCallback? onOpenLibrary;
  final VoidCallback? onOpenSpaceFeed;
  final ImageProvider? avatar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconStyle = _barIconStyle(context);
    return Material(
      color: context.surfaceColor(SurfaceRole.pane),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: context.surfaceEdge(SurfaceRole.pane)),
        ),
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (onOpenLibrary != null)
                  IconButton(
                    tooltip: context.l10n.libraryLabel,
                    onPressed: onOpenLibrary,
                    icon: const Icon(AppIcons.menu),
                  ),
                if (onBackToFeed != null)
                  IconButton(
                    tooltip: context.l10n.home,
                    onPressed: onBackToFeed,
                    icon: const Icon(AppIcons.chevronBack),
                  ),
                if (onOpenNotifications != null)
                  IconButton(
                    style: iconStyle,
                    tooltip: context.l10n.notifications,
                    onPressed: onOpenNotifications,
                    icon: Badge(
                      isLabelVisible: unreadNotifications > 0,
                      label: Text(
                        unreadNotifications > 99
                            ? '99+'
                            : '$unreadNotifications',
                      ),
                      child: const Icon(AppIcons.bell),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (room != null && onGoHome != null)
                  IconButton(
                    tooltip: context.l10n.workspaceHome,
                    onPressed: onGoHome,
                    icon: const Icon(AppIcons.house),
                  ),
                if (onOpenAdmin != null)
                  IconButton.filledTonal(
                    style: iconStyle,
                    tooltip: context.l10n.admin,
                    onPressed: onOpenAdmin,
                    icon: const Icon(AppIcons.layoutDashboard),
                  ),
                if (onOpenSpaceFeed != null)
                  IconButton(
                    style: iconStyle,
                    tooltip: context.l10n.spaceFeed,
                    onPressed: onOpenSpaceFeed,
                    icon: const Icon(AppIcons.feed),
                  ),
                if (onOpenWidgetsLibrary != null)
                  IconButton(
                    style: iconStyle,
                    tooltip: context.l10n.widgetsWindows,
                    onPressed: onOpenWidgetsLibrary,
                    icon: const Icon(AppIcons.miniApps),
                  ),
                if (menuActions.isNotEmpty)
                  AppPopupMenuButton<MenuAction>(
                    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                    icon: const Icon(AppIcons.more),
                    onSelected: (a) => a.onTap(),
                    itemBuilder: (_) => [
                      for (final a in menuActions)
                        PopupMenuItem<MenuAction>(
                          value: a,
                          child: Row(
                            children: [
                              a.icon,
                              const SizedBox(width: 12),
                              Flexible(child: Text(a.label)),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (onOpenProfile != null)
                  Builder(
                    builder: (context) => Tooltip(
                      message: context.l10n.data(
                        WorkspaceHeader.profileTooltip,
                      ),
                      child: InkWell(
                        onTap: () => onOpenProfile!(context),
                        customBorder: const CircleBorder(),
                        child: HaloRing(
                          pad: 1.5,
                          identity: HaloRingCache.person(accountId),
                          borderRadius: BorderRadius.circular(16),
                          child: AvatarFace(
                            size: 32,
                            borderRadius: BorderRadius.circular(16),
                            backgroundColor: scheme.primary.withValues(
                              alpha: .18,
                            ),
                            foregroundImage: avatar,
                            onImageError: avatar == null ? null : (_, __) {},
                            child: Text(
                              handle.isEmpty ? 'ME' : handle[0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: AppText.small,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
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

/// A bell-shaped bump growing out of the right edge, tapering to nothing at
/// its top and bottom. Used by the gadgets handle.
/// Kashi top-bar wordmark: "buddy" with its Persian name, بادی.
class _KashiWordmark extends StatelessWidget {
  const _KashiWordmark({this.persian = true});

  /// Show the Persian name beside the Latin one.
  final bool persian;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Buddy',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'buddy',
            maxLines: 1,
            style: TextStyle(
              fontSize: AppText.heading,
              fontWeight: FontWeight.w700,
              letterSpacing: -.3,
              height: 1.1,
              color: scheme.onSurface,
            ),
          ),
          if (persian) ...[
            const SizedBox(width: 6),
            Text(
              'بادی',
              maxLines: 1,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: AppText.label,
                fontWeight: FontWeight.w500,
                height: 1.1,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

