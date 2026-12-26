import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/space.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/bot_avatar.dart';

/// A workspace or a direct-chat space the caller can add a listing into.
class _SpaceChoice {
  const _SpaceChoice({
    required this.id,
    required this.title,
    required this.direct,
  });

  final String id;
  final String title;
  final bool direct;
}

class _AddToDialog extends StatefulWidget {
  const _AddToDialog({required this.dependencies, required this.listingName});

  final AppDependencies dependencies;
  final String listingName;

  @override
  State<_AddToDialog> createState() => _AddToDialogState();
}

class _AddToDialogState extends State<_AddToDialog> {
  List<_SpaceChoice> _workspaces = const [];
  List<_SpaceChoice> _directs = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.dependencies.service.fetchSpaces(),
        widget.dependencies.service.fetchChats(),
      ]);
      if (!mounted) return;
      final spaces = results[0] as List<Workspace>;
      final chats = results[1] as List<ChatSummary>;
      final seenDirect = <String>{};
      setState(() {
        _workspaces = [
          for (final space in spaces)
            if (space.id.isNotEmpty && space.spaceKind != 'direct')
              _SpaceChoice(
                id: space.id,
                title: space.name.isEmpty ? context.l10n.workspace : space.name,
                direct: false,
              ),
        ];
        _directs = [
          for (final chat in chats)
            if (chat.direct &&
                chat.spaceId.isNotEmpty &&
                seenDirect.add(chat.spaceId))
              _SpaceChoice(id: chat.spaceId, title: chat.title, direct: true),
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 16, 8, 12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.addToASpace,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: context.weight(700),
                      letterSpacing: -.3,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 12)),
              child: Text(
                context.l10n.chooseWhereShouldLiveAWorkspace(widget.listingName),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            SizedBox(height: context.space(12)),
            Expanded(child: _body(scheme)),
          ],
        ),
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    if (_loading) {
      return const SkeletonList(itemCount: 4);
    }
    if (_error != null) {
      return PanelEmpty(
        icon: AppIcons.circleAlert,
        title: context.l10n.couldNotLoadSpaces,
        message: _error!,
      );
    }
    if (_workspaces.isEmpty && _directs.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.boxes,
        title: context.l10n.noSpacesYet,
        message:
            context.l10n.createAWorkspaceOrOpenA,
      );
    }
    return ListView(
      children: [
        if (_workspaces.isNotEmpty) ...[
          SectionTitle(context.l10n.workspaces),
          SizedBox(height: context.space(4)),
          for (final space in _workspaces) _choiceTile(space, scheme),
        ],
        if (_directs.isNotEmpty) ...[
          if (_workspaces.isNotEmpty) SizedBox(height: context.space(12)),
          SectionTitle(context.l10n.directChats),
          SizedBox(height: context.space(4)),
          for (final chat in _directs) _choiceTile(chat, scheme),
        ],
      ],
    );
  }

  Widget _choiceTile(_SpaceChoice choice, ColorScheme scheme) {
    return ListTile(
      contentPadding: context.insets(const EdgeInsets.symmetric(horizontal: 4)),
      leading: Icon(
        choice.direct ? AppIcons.messagesSquare : AppIcons.boxes,
        color: scheme.primary,
      ),
      title: Text(
        choice.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: context.weight(700)),
      ),
      subtitle: Text(choice.direct ? context.l10n.directChat : context.l10n.workspace),
      onTap: () => Navigator.pop(context, choice),
    );
  }
}

/// Dialog that lets the user publish one of their bots to the marketplace.
class PublishDialog extends StatefulWidget {
  const PublishDialog({required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<PublishDialog> {
  List<Bot> _bots = [];
  bool _loading = true;
  String _type = 'agent';
  Bot? _selected;
  final nameController = TextEditingController();
  final descController = TextEditingController();
  double _price = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    nameController.dispose();
    descController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bots = await widget.dependencies.service.fetchBots();
      setState(() {
        _bots = bots;
        final agents = bots.where((b) => b.kind == _type);
        _selected = agents.isNotEmpty
            ? agents.first
            : bots.isEmpty
            ? null
            : bots.first;
        if (_selected?.isTool ?? false) _type = 'tool';
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final bot = _selected;
    if (bot == null) return;
    final price = creditsToLedger(_price);
    try {
      await widget.dependencies.service.publishListing(
        botId: bot.id,
        type: _type,
        name: nameController.text.trim().isEmpty
            ? bot.name
            : nameController.text.trim(),
        description: descController.text.trim(),
        price: price,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.publishFailed(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = _bots.where((b) => b.kind == _type).toList();
    return AppFormFrame(
      icon: AppIcons.store,
      title: context.l10n.publishToTheMarket,
      subtitle: context.l10n.pickOneOfYourBotsAnd,
      submit: context.l10n.publish,
      onSubmit: _loading || _selected == null ? null : _submit,
      children: [
        if (_loading)
          const SkeletonField()
        else if (_bots.isEmpty)
          Text(
            context.l10n.youHaveNoBotsYetCreate,
            style: TextStyle(color: scheme.onSurfaceVariant),
          )
        else ...[
          AppSegmentedField<String>(
            label: context.l10n.type,
            value: _type,
            onChanged: (v) => setState(() {
              _type = v;
              final match = _bots.where((b) => b.kind == v);
              _selected = match.isEmpty ? null : match.first;
            }),
            choices: [
              AppChoice('agent', context.l10n.agent, icon: AppIcons.bot),
              AppChoice('tool', context.l10n.app, icon: AppIcons.layoutGrid),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFieldLabel(context.l10n.bot),
              if (shown.isEmpty)
                Text(
                  _type == 'agent'
                      ? context.l10n.youHaveNoAgentsYet
                      : context.l10n.youHaveNoAppsYet,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              for (final b in shown)
                Padding(
                  padding: context.insets(const EdgeInsets.only(bottom: 6)),
                  child: Material(
                    color: _selected?.id == b.id
                        ? ThemeRoles.selectedFill(context)
                        : context.surfaceColor(SurfaceRole.card),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppShape.controlOf(context),
                      ),
                      side: _selected?.id == b.id
                          ? BorderSide(
                              color: scheme.primary.withValues(alpha: .35),
                            )
                          : context.surfaceEdge(SurfaceRole.card),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => setState(() => _selected = b),
                      leading: BotAvatar(
                        bot: b,
                        radius: 20,
                      ),
                      title: Text(
                        b.name,
                        style: TextStyle(fontWeight: context.weight(700)),
                      ),
                      subtitle: Text('${b.kindLabel} · ${b.status}'),
                      trailing: _selected?.id == b.id
                          ? Icon(
                              AppIcons.circleCheck,
                              color: scheme.primary,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          TextField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: context.l10n.listingTitle,
              hintText: _selected?.name,
              helperText: context.l10n.leaveEmptyToUseTheBot,
            ),
          ),
          TextField(
            controller: descController,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: context.l10n.description,
              alignLabelWithHint: true,
            ),
          ),
          AppAmountField(
            label: context.l10n.price,
            hint: _price == 0
                ? context.l10n.freeToAddUsageIsStill2
                : '≈ ${formatLedgerUsd(creditsToLedger(_price))}',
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
Future<bool> addMarketListingToSpace(
  BuildContext context,
  AppDependencies dependencies,
  MarketListing listing,
) async {
  final choice = await showAdaptivePanel<_SpaceChoice>(
    context,
    _AddToDialog(dependencies: dependencies, listingName: listing.name),
    maxWidth: 440,
    maxHeight: 560,
  );
  if (choice == null || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  try {
    await dependencies.service.installListing(listing.id, spaceId: choice.id);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.addedTo(listing.name, choice.title))),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.couldNotAdd2(listing.name, e))),
    );
    return false;
  }
}
