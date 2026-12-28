import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/space.dart';
import '../../../shared/widgets/bot_avatar.dart';

/// A workspace or a direct-chat space the caller can add a listing into.
class _SpaceChoice {
  const _SpaceChoice({required this.id, required this.title, required this.direct});

  final String id;
  final String title;
  final bool direct;
}

class _AddToDialog extends ConsumerStatefulWidget {
  const _AddToDialog({required this.listingName});
  final String listingName;

  @override
  ConsumerState<_AddToDialog> createState() => _AddToDialogState();
}

class _AddToDialogState extends ConsumerState<_AddToDialog> {
  List<_SpaceChoice> _workspacesOf(List<Workspace> spaces) => [
    for (final space in spaces)
      if (space.id.isNotEmpty && space.spaceKind != 'direct')
        _SpaceChoice(id: space.id, title: space.name.isEmpty ? context.l10n.workspace : space.name, direct: false),
  ];

  List<_SpaceChoice> _directsOf(List<ChatSummary> chats) {
    final seen = <String>{};
    return [
      for (final chat in chats)
        if (chat.direct && chat.spaceId.isNotEmpty && seen.add(chat.spaceId))
          _SpaceChoice(id: chat.spaceId, title: chat.title, direct: true),
    ];
  }

  @override
  Widget build(BuildContext context) => PanelScaffold(
    header: PanelHeader(
      title: context.l10n.addToASpace,
      subtitle: context.l10n.chooseWhereShouldLiveAWorkspace(widget.listingName),
      onClose: () => Navigator.maybePop(context),
    ),
    body: _body(),
  );

  Widget _body() {
    final spaces = ref.watch(mySpacesProvider);
    final chats = ref.watch(directChatsProvider);
    final error = spaces.error ?? chats.error;
    if (error == null && !(spaces.hasValue && chats.hasValue)) return const SkeletonList(itemCount: 4);
    if (!(spaces.hasValue && chats.hasValue)) {
      return ListView(children: [SettingsError(errorText(error!))]);
    }
    final places = [
      (context.l10n.workspaces, AppIcons.boxes, _workspacesOf(spaces.requireValue)),
      (context.l10n.directChats, AppIcons.messagesSquare, _directsOf(chats.requireValue)),
    ];
    if (places.every((p) => p.$3.isEmpty)) {
      return ListView(
        children: [
          NothingHere(
            icon: AppIcons.boxes,
            title: context.l10n.noSpacesYet,
            text: context.l10n.createAWorkspaceOrOpenA,
          ),
        ],
      );
    }
    return ListView(
      padding: context.insets(const EdgeInsets.only(bottom: 16)),
      children: [
        for (final (title, icon, choices) in places)
          if (choices.isNotEmpty) ...[
            SectionTitle(title),
            ListCard(
              children: [
                for (final choice in choices)
                  AppRow(leading: IconTile(icon), title: choice.title, onTap: () => Navigator.pop(context, choice)),
              ],
            ),
          ],
      ],
    );
  }
}

/// Dialog that lets the user publish one of their bots to the marketplace.
class PublishDialog extends ConsumerStatefulWidget {
  const PublishDialog({super.key});

  @override
  ConsumerState<PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends ConsumerState<PublishDialog> {
  String? _type;
  String? _selectedId;
  final nameController = TextEditingController();
  final descController = TextEditingController();
  double _price = 0;

  @override
  void dispose() {
    nameController.dispose();
    descController.dispose();
    super.dispose();
  }

  Future<void> _submit(Bot bot, String type) async {
    final price = creditsToLedger(_price);
    try {
      await ref
          .read(buddyServiceProvider)
          .publishListing(
            botId: bot.id,
            type: type,
            name: nameController.text.trim().isEmpty ? bot.name : nameController.text.trim(),
            description: descController.text.trim(),
            price: price,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      context.showMessage(context.l10n.publishFailed(errorText(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(myBotsProvider);
    final loading = read.isLoading && !read.hasValue;
    final bots = read.value ?? const <Bot>[];
    // Agents first; a person who only made apps starts at the apps.
    final type = _type ?? (bots.isNotEmpty && bots.every((b) => b.isTool) ? 'tool' : 'agent');
    final shown = bots.where((b) => b.kind == type).toList();
    final selected = shown.where((b) => b.id == _selectedId).firstOrNull ?? shown.firstOrNull;
    return AppFormFrame(
      title: context.l10n.publishToTheMarket,
      subtitle: context.l10n.pickOneOfYourBotsAnd,
      submit: context.l10n.publish,
      onSubmit: selected == null ? null : () => _submit(selected, type),
      children: [
        if (loading)
          const SkeletonField()
        else if (bots.isEmpty)
          Text(context.l10n.youHaveNoBotsYetCreate, style: AppRow.subtitleStyle(context))
        else ...[
          AppSegmentedField<String>(
            label: context.l10n.type,
            value: type,
            onChanged: (v) => setState(() {
              _type = v;
              _selectedId = null;
            }),
            choices: [
              AppChoice('agent', context.l10n.agent, icon: AppIcons.bot),
              AppChoice('tool', context.l10n.app, icon: AppIcons.layoutGrid),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFieldLabel(type == 'agent' ? context.l10n.agent : context.l10n.app),
              if (shown.isEmpty)
                Text(
                  type == 'agent' ? context.l10n.youHaveNoAgentsYet : context.l10n.youHaveNoAppsYet,
                  style: AppRow.subtitleStyle(context),
                )
              else
                ListCard(
                  children: [
                    for (final b in shown)
                      AppRow(
                        leading: BotAvatar(bot: b, size: context.metrics.avatar),
                        title: b.name,
                        subtitle: Text(context.l10n.dataLoose(b.status), style: AppRow.subtitleStyle(context)),
                        end: RowTick(on: selected?.id == b.id),
                        onTap: () => setState(() => _selectedId = b.id),
                      ),
                  ],
                ),
            ],
          ),
          AppTextField(
            controller: nameController,
            label: context.l10n.listingTitle,
            hint: selected?.name,
            help: context.l10n.leaveEmptyToUseTheBot,
          ),
          AppTextField(controller: descController, label: context.l10n.description, lines: 2),
          AppAmountField(
            label: context.l10n.price,
            hint: _price == 0 ? context.l10n.freeToAddUsageIsStill2 : '≈ ${formatLedgerUsd(creditsToLedger(_price))}',
            value: _price,
            max: 5000,
            step: 10,
            decimals: 0,
            unit: 'credits',
            presets: const [0, 50, 100, 500, 1000],
            presetLabel: (v) => v == 0 ? context.l10n.free : compactDecimal(v),
            format: (v) => v == 0 ? context.l10n.free : '${compactDecimal(v)} ${appL10n.data('credits')}',
            onChanged: (v) => setState(() => _price = v),
          ),
        ],
      ],
    );
  }
}

/// Asks where to put [listing] (a workspace or a direct chat) and installs
/// it there. Shared by the Store's Discover tab and Explore's "Get" buttons.
/// Returns whether it was added.
Future<bool> addMarketListingToSpace(BuildContext context, MarketListing listing) async {
  final choice = await showAdaptivePanel<_SpaceChoice>(
    context,
    _AddToDialog(listingName: listing.name),
    maxWidth: 440,
    maxHeight: 560,
  );
  if (choice == null || !context.mounted) return false;
  final messenger = context.messenger;
  final l10n = context.l10n;
  try {
    await context.read(buddyServiceProvider).installListing(listing.id, spaceId: choice.id);
    messenger(l10n.addedTo(listing.name, choice.title));
    return true;
  } catch (e) {
    messenger(l10n.couldNotAdd2(listing.name, errorText(e)));
    return false;
  }
}
