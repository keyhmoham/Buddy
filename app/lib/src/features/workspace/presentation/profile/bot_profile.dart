import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/sky_ui.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../../tools/presentation/connect/mcp_connect_dialog.dart';
import '../workspace_format.dart';
import 'bot_profile_model.dart';
import 'direct_chat.dart';
import '../../../../core/utils/capitalized.dart';

/// An agent or an app.
class BotProfilePage extends StatelessWidget {
  const BotProfilePage({
    super.key,
    required this.dependencies,
    required this.isAgent,
    this.botId = '',
    this.name = '',
    this.spaceId = '',
  });
  final AppDependencies dependencies;
  final bool isAgent;
  final String botId;
  final String name;

  /// The space the profile was opened from: where it can be added.
  final String spaceId;

  @override
  Widget build(BuildContext context) => ProfilePage<BotProfileModel>(
    create: () => BotProfileModel(
      service: dependencies.service,
      isAgent: isAgent,
      botId: botId,
      name: name,
      spaceId: spaceId,
    ),
    view: _view,
  );

  ProfileView _view(BuildContext context, BotProfileModel model) {
    final b = model.bot!;
    final idle = !model.busy;
    final kind = isAgent ? context.l10n.agent : context.l10n.app;
    return ProfileView(
      avatar: BotAvatar.fromFields(
        id: b.id,
        name: b.name,
        kind: b.kind.isNotEmpty ? b.kind : (isAgent ? 'agent' : 'tool'),
        avatar: b.avatar,
        size: profileAvatarSize,
      ),
      name: b.name,
      status: [
        kind,
        if (b.ownerHandle.isNotEmpty) context.l10n.by2(b.ownerHandle),
      ].join(' · '),
      bot: isAgent,
      actions: [
        ProfileCommands.message(
          context,
          idle
              ? () => messageFromProfile(context, model, dependencies, b.id)
              : null,
        ),
        if (model.canAdd)
          ProfileCommands.join(
            context,
            label: model.inSpace
                ? inlineText(context, 'Added', 'افزوده شد')
                : inlineText(context, 'Add to space', 'افزودن به فضا'),
            done: model.inSpace,
            onTap: idle && !model.inSpace ? () => _add(context, model) : null,
          ),
        ProfileCommands.share(
          context,
          context.l10n.onBuddy2(kind, b.name),
          about: b.description,
        ),
      ],
      modules: [
        ProfileModule(
          ProfilePlace.facts,
          ProfileFacts([
            (
              value: b.status.isEmpty ? '–' : context.l10n.data(capitalized(b.status)),
              label: context.l10n.data('Status'),
              onTap: null,
            ),
            (
              value: '${b.installs}',
              label: context.l10n.data('Installs'),
              onTap: null,
            ),
            (
              value: fmtDuration(b.uptimeSec),
              label: context.l10n.data('Uptime'),
              onTap: null,
            ),
          ]),
        ),
        ProfileModule(ProfilePlace.about, _about(context, b)),
        for (final section in _details(context, b))
          ProfileModule(ProfilePlace.details, section),
      ],
    );
  }

  Widget _about(BuildContext context, BotProfile b) => ProfileSection(
    title: inlineText(context, 'About', 'درباره'),
    children: [
      if (b.description.isNotEmpty)
        ProfileRow(
          key: const ValueKey('profile-about'),
          label: inlineText(context, 'Description', 'توضیحات'),
          value: b.description,
        ),
      if (b.ownerHandle.isNotEmpty)
        ProfileRow(
          icon: AppIcons.person,
          label: context.l10n.owner,
          value: '\u200E@${b.ownerHandle}',
          onTap: b.ownerId.isEmpty
              ? null
              : () => unawaited(
                  AppRoutes.current.openAccountProfile(
                    context,
                    dependencies,
                    accountId: b.ownerId,
                    handle: b.ownerHandle,
                  ),
                ),
        ),
    ],
  );

  /// How it runs, what it used, what it costs and what it is made of.
  List<Widget> _details(BuildContext context, BotProfile b) {
    final l10n = context.l10n;
    final cpu = b.resources['cpu'] as num?;
    final ram = b.resources['memory_mb'] as num?;
    final disk = b.resources['disk_mb'] as num?;
    final costPerMinute = b.cost['per_minute'] as num?;
    final category = b.listing['category'] as String? ?? '';
    Widget row(IconData icon, String label, String value) => ProfileRow(
      icon: icon,
      label: label,
      value: localDigits(context, value),
      copy: false,
    );
    return [
      ProfileSection(
        title: l10n.runtime,
        children: [
          if (b.vmType.isNotEmpty)
            row(AppIcons.activity, 'VM', b.vmType.toUpperCase()),
          row(
            AppIcons.layoutGrid,
            l10n.frontend,
            b.hasFrontend ? 'Elpian' : l10n.data('None'),
          ),
          if (b.imageRef.isNotEmpty)
            ProfileRow(
              icon: AppIcons.layers,
              label: l10n.image,
              value: b.imageRef,
            ),
          if (cpu != null) row(AppIcons.brain, 'CPU', '$cpu vCPU'),
          if (ram != null) row(AppIcons.brain, 'RAM', '$ram MB'),
          if (disk != null) row(AppIcons.brain, l10n.disk, '$disk MB'),
        ],
      ),
      ProfileSection(
        title: l10n.usage,
        children: [
          row(AppIcons.chartColumn, l10n.tokens, '${b.tokens}'),
          if (costPerMinute != null)
            row(
              AppIcons.wallet,
              inlineText(context, 'Cost per minute', 'هزینه‌ی هر دقیقه'),
              '$costPerMinute',
            ),
        ],
      ),
      if (b.listing.isNotEmpty)
        ProfileSection(
          title: l10n.marketplace,
          children: [
            row(
              AppIcons.store,
              l10n.price,
              b.price == 0 ? l10n.free : '${b.price}',
            ),
            if (category.isNotEmpty)
              row(AppIcons.shapes, l10n.category, l10n.dataLoose(category)),
          ],
        ),
      if (b.entities.isNotEmpty)
        ProfileSection(
          title: l10n.entities,
          children: [
            Padding(
              padding: context.insets(const EdgeInsets.all(12)),
              child: Wrap(
                spacing: context.space(8),
                runSpacing: context.space(8),
                children: [
                  for (final key in b.entities) SoftMetaChip(label: key),
                ],
              ),
            ),
          ],
        ),
    ];
  }

  Future<void> _add(BuildContext context, BotProfileModel model) async {
    final l10n = context.l10n, b = model.bot!;
    final added = await context.change(model, () async {
      await model.addToSpace();
      return l10n.addedToThisWorkspace(b.name);
    }, failed: l10n.actionFailed);
    if (!added || b.kind != 'tool' || !context.mounted) return;
    await connectMcpToolIfNeeded(
      context,
      dependencies.service,
      botId: b.id,
      spaceId: spaceId,
      name: b.name,
    );
  }
}
