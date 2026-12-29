import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/context_extensions.dart';
import '../../core/utils/error_text.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/widgets/app_menu.dart';
import '../../design/widgets/corner_clip.dart';
import '../../design/widgets/docked_panel.dart';
import '../../design/widgets/near_end.dart';
import '../../design/widgets/page_app_bar.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/profile_parts.dart';
import '../../design/widgets/skeleton.dart';
import 'profile_model.dart';
import 'profile_view.dart';

/// Opens a profile the one way the app does: a page on a phone, a panel at the
/// page's end on a wide screen. Returns what the page was closed with.
Future<T?> openProfile<T>(BuildContext context, WidgetBuilder page) =>
    showPageOrDock<T>(context, page, barrierLabel: context.l10n.closeProfile);

/// The app's one profile page. [create] makes what the page knows, [view] says
/// what is on it, and this draws it the same for everyone: the picture and the
/// name, at most four things to do, then the modules in their fixed order.
class ProfilePage<M extends ProfileModel> extends StatefulWidget {
  const ProfilePage({super.key, required this.create, required this.view});
  final M Function() create;
  final ProfileView Function(BuildContext context, M model) view;

  @override
  State<ProfilePage<M>> createState() => _ProfilePageState<M>();
}

class _ProfilePageState<M extends ProfileModel> extends State<ProfilePage<M>> {
  late final M _model = widget.create();

  @override
  void initState() {
    super.initState();
    unawaited(_model.load());
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) {
      final view = _model.ready ? widget.view(context, _model) : null;
      final menu = view?.shownMenu ?? const [];
      return Scaffold(
        // The name under the picture is the page's title.
        appBar: PageAppBar(title: const SizedBox.shrink(), actions: [if (menu.isNotEmpty) ProfileMenuButton(menu)]),
        body: SafeArea(
          child: view == null && _model.error.isNotEmpty
              ? _Failed(message: _model.error, onRetry: _model.load)
              : RefreshIndicator(onRefresh: _model.load, child: _scroll(context, view)),
        ),
      );
    },
  );
}

/// The profile, and under it the long list some have.
Widget _scroll(BuildContext context, ProfileView? view) {
  final side = context.metrics.gutter, end = context.space(32);
  final top = view == null ? const ProfileSkeleton() : ProfileContent(view);
  final feed = view?.feed;
  if (feed == null) return ListView(padding: EdgeInsets.fromLTRB(side, 0, side, end), children: [top]);
  return NearEnd(
    onNear: feed.onNearEnd ?? () {},
    within: 700,
    fill: true,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: top),
              if (feed.above != null) SliverToBoxAdapter(child: feed.above),
              feed.sliver,
              if (feed.below != null) SliverToBoxAdapter(child: feed.below),
            ],
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: end)),
      ],
    ),
  );
}

/// What a [ProfileView] looks like, without a page around it: the settings show
/// the person's own like this.
class ProfileContent extends StatelessWidget {
  const ProfileContent(this.view, {super.key});
  final ProfileView view;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (view.banner case final banner?)
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 16)),
          child: CornerClip(
            corners: context.corners(AppShape.inner),
            child: SizedBox(height: 120, child: banner),
          ),
        ),
      ProfileHero(
        avatar: view.avatar,
        name: view.name,
        nameKey: view.nameKey,
        status: view.status,
        online: view.online,
        verified: view.verified,
        bot: view.bot,
        warning: view.warning,
      ),
      ProfileActions(
        children: [
          for (final a in view.shownActions)
            Builder(
              builder: (context) => ProfileAction(
                key: ValueKey(a.id),
                icon: a.icon,
                label: a.label,
                destructive: a.danger,
                onTap: a.onTap == null ? null : () => a.onTap!(context),
              ),
            ),
        ],
      ),
      ...view.shownModules,
    ],
  );
}

/// The three dots of a profile, for what has no tile.
class ProfileMenuButton extends StatelessWidget {
  const ProfileMenuButton(this.commands, {super.key});
  final List<ProfileCommand> commands;

  @override
  Widget build(BuildContext context) => RoundAction(
    key: const ValueKey('profile-menu'),
    icon: AppIcons.more,
    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
    onPressed: () async {
      final picked = await showButtonMenu<ProfileCommand>(context, [
        for (final c in commands)
          if (c.onTap != null) menuItem(c, c.icon, c.label, danger: c.danger),
      ]);
      if (context.mounted) picked?.onTap?.call(context);
    },
  );
}

/// A profile that is still being read.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      children: [
        const SkeletonCircle(size: profileAvatarSize),
        SizedBox(height: context.space(16)),
        const SkeletonLine(width: 160, height: 18),
        SizedBox(height: context.space(8)),
        const SkeletonLine(width: 110),
        SizedBox(height: context.space(20)),
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: context.space(8)),
              const Expanded(child: SkeletonBox(height: 72, radius: AppShape.inner)),
            ],
          ],
        ),
        SizedBox(height: context.space(20)),
        const SkeletonBox(height: 192, radius: AppShape.inner),
      ],
    ),
  );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      NothingHere(
        icon: AppIcons.info,
        title: message,
        below: Center(
          child: TextButton(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
        ),
      ),
    ],
  );
}

extension ProfileChanges on BuildContext {
  /// Runs a change of [model], then says what came of it: the words [change]
  /// returns, if any, or why it failed ([failed] puts that into words; by
  /// default it is what the network answered). True when it went through.
  Future<bool> change(
    ProfileModel model,
    Future<Object?> Function() change, {
    String Function(Object error)? failed,
  }) async {
    if (model.busy) return false;
    try {
      final said = await model.run(change);
      if (mounted && said is String) showMessage(said);
      return true;
    } catch (e) {
      if (mounted) {
        showMessage(failed?.call(e) ?? (errorText(e)));
      }
      return false;
    }
  }
}
