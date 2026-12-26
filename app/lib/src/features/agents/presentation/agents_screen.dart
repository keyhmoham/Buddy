import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/tool_models.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../tools/data/tools_api.dart';
import '../../tools/presentation/app_frontend_screen.dart';
import '../../tools/presentation/tool_create_form.dart';
import '../../tools/presentation/tool_screen.dart';
import 'agent_chat_sheet.dart';
import 'agent_create_form.dart';
import 'agent_profile_form.dart';

/// The agents and apps the signed-in person created, as the body of the Bots
/// tab of the Store page. They stay editable after they were created.
class AgentsScreen extends StatefulWidget {
  const AgentsScreen({
    super.key,
    required this.dependencies,
    this.query = '',
    this.padding,
    this.onChanged,
  });

  final AppDependencies dependencies;

  /// Only the bots with this in their name.
  final String query;

  /// The edges of the page when null.
  final EdgeInsets? padding;

  /// The bots are not what they were.
  final VoidCallback? onChanged;

  /// The bots there is something to do with: a sandbox is part of another.
  static List<Bot> shownOf(List<Bot> bots) => [
    for (final b in bots)
      if (b.isAgent || (b.isTool && !b.isSandbox)) b,
  ];

  @override
  State<AgentsScreen> createState() => AgentsScreenState();
}

class AgentsScreenState extends State<AgentsScreen> {
  EdgeInsets get _padding =>
      widget.padding ??
      EdgeInsets.symmetric(horizontal: context.metrics.gutter);

  List<Bot> _bots = [];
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
      final bots = await widget.dependencies.service.fetchBots();
      if (!mounted) return;
      setState(() {
        _bots = bots;
        _loading = false;
      });
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  /// Makes a new agent, or an app when [what] is 'tool'.
  Future<void> create(String what) =>
      what == 'tool' ? _createTool() : _createAgent();

  /// A tool: one form for its backend (external, managed or installed) and
  /// its frontend (none or static).
  Future<void> _createTool() async {
    final draft = await showCreateToolForm(context);
    if (draft == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ToolsApi.of(widget.dependencies.service).create(draft);
      messenger.showSnackBar(SnackBar(content: Text(inLanguage('${draft.name} created', '${draft.name} ساخته شد'))));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.createFailed(e))));
    }
  }

  Future<void> _createAgent() async {
    final result = await showCreateBotForm(context,
        loadLlmCatalog: widget.dependencies.service.fetchLlmCatalog);
    if (result == null || !mounted) return;
    try {
      final created = await widget.dependencies.service.createBot(
        name: result.name,
        kind: result.kind,
        vmType: result.vmType,
        description: result.description,
        instructions: result.instructions,
        provider: result.provider,
        model: result.model,
        maxTurns: result.maxTurns,
        maxTokens: result.maxTokens,
        skills: result.skills,
        module: result.module,
        frontend: result.frontend.isEmpty ? null : result.frontend,
        widgetDsl: result.widgetDsl,
        cpu: result.cpu,
        memoryMb: result.memoryMb,
        diskMb: result.diskMb,
      );
      if (result.avatar.isNotEmpty && created.id.isNotEmpty) {
        // Its creature, kept in the avatar field as the Expo client does.
        try {
          await widget.dependencies.service
              .setBotAvatar(created.id, result.avatar);
        } catch (_) {
          // The agent exists; it shows its initials until a creature is set.
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(inLanguage('${result.name} created', '${result.name} ساخته شد'))));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.createFailed(e))));
    }
  }

  /// Opens an agent's form filled with how it is configured today and saves
  /// what was changed.
  Future<void> _editAgent(Bot bot) async {
    final service = widget.dependencies.service;
    final messenger = ScaffoldMessenger.of(context);
    final BotFormResult before;
    try {
      before = BotFormResult.fromDetail(await service.fetchBotDetail(bot.id))
          .withAvatar(bot.avatar);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.couldNotLoad2(e))));
      return;
    }
    if (!mounted) return;
    final after = await showEditBotForm(context,
        initial: before, loadLlmCatalog: service.fetchLlmCatalog);
    if (after == null || !mounted) return;
    T? changed<T>(T now, T was) => now == was ? null : now;
    final skills = [for (final s in after.skills) s['name']];
    final skillsBefore = [for (final s in before.skills) s['name']];
    final resized = after.cpu != before.cpu ||
        after.memoryMb != before.memoryMb ||
        after.diskMb != before.diskMb;
    final backbone =
        after.provider != before.provider || after.model != before.model;
    final reskilled = !listEquals(skills, skillsBefore);
    if (after.name == before.name &&
        after.description == before.description &&
        after.instructions == before.instructions &&
        after.maxTurns == before.maxTurns &&
        after.maxTokens == before.maxTokens &&
        !backbone &&
        !reskilled &&
        !resized &&
        after.avatar == before.avatar) {
      return;
    }
    try {
      await service.editBot(
        bot.id,
        name: changed(after.name, before.name),
        description: changed(after.description, before.description),
        instructions: changed(after.instructions, before.instructions),
        provider: backbone ? after.provider : null,
        model: backbone ? after.model : null,
        maxTurns: changed(after.maxTurns, before.maxTurns),
        maxTokens: changed(after.maxTokens, before.maxTokens),
        skills: reskilled ? after.skills : null,
        cpu: resized ? after.cpu : null,
        memoryMb: resized ? after.memoryMb : null,
        diskMb: resized ? after.diskMb : null,
      );
      if (after.avatar != before.avatar) {
        await service.setBotAvatar(bot.id, after.avatar);
      }
      messenger.showSnackBar(SnackBar(content: Text('${after.name} saved')));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.saveFailed(e))));
    }
  }

  /// A tool: its form filled with what it was made from; a tool made before
  /// tools had one form: its name and description.
  Future<void> _editTool(Bot bot) async {
    final service = widget.dependencies.service;
    final messenger = ScaffoldMessenger.of(context);
    if (!bot.isUnifiedTool) {
      await _editProfile(bot);
      return;
    }
    final api = ToolsApi.of(service);
    final ToolInfo tool;
    try {
      tool = await api.get(bot.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.couldNotLoad2(e))));
      return;
    }
    if (!mounted) return;
    if (!tool.editable) {
      messenger.showSnackBar(
          SnackBar(content: Text(context.l10n.onlyTheAppSOwnerCan)));
      return;
    }
    final changes = await showEditToolForm(context, tool);
    if (changes == null || !mounted) return;
    try {
      final saved = await api.edit(bot.id, changes);
      messenger.showSnackBar(SnackBar(
          content:
              Text(inLanguage('${saved.name.isEmpty ? tool.name : saved.name} saved', '${saved.name.isEmpty ? tool.name : saved.name} ذخیره شد'))));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.saveFailed(e))));
    }
  }

  Future<void> _editProfile(Bot bot) async {
    final service = widget.dependencies.service;
    final messenger = ScaffoldMessenger.of(context);
    final String description;
    try {
      description =
          '${(await service.fetchBotDetail(bot.id))['description'] ?? ''}';
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.couldNotLoad2(e))));
      return;
    }
    if (!mounted) return;
    final edited = await showAppForm<(String, String)>(
        context, ProfileForm(name: bot.name, description: description));
    if (edited == null || !mounted) return;
    final (name, about) = edited;
    try {
      await service.editBot(bot.id,
          name: name == bot.name ? null : name,
          description: about == description ? null : about);
      messenger.showSnackBar(SnackBar(content: Text(inLanguage('$name saved', '$name ذخیره شد'))));
      await _load();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.saveFailed(e))));
    }
  }

  /// Sets or clears an agent's or an app's picture.
  Future<void> _setAvatar(Bot bot, String fileId) async {
    await widget.dependencies.service.setBotAvatar(bot.id, fileId);
    if (!mounted) return;
    setState(() => _bots = [
          for (final b in _bots) b.id == bot.id ? b.withAvatar(fileId) : b
        ]);
  }

  Future<void> _lifecycle(Bot bot, String op) async {
    try {
      await widget.dependencies.service.botLifecycle(bot.id, op);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(inLanguage('$op failed: $e', '${appL10n.dataLoose(op)} انجام نشد: $e'))));
    }
  }

  void _openApp(Bot bot) {
    if (bot.isUnifiedTool) {
      _openTool(bot);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            AppFrontendScreen(dependencies: widget.dependencies, bot: bot)));
  }

  /// A tool runs in a space; from here, the owner's home space (it is added
  /// there first when it is not yet).
  Future<void> _openTool(Bot bot) async {
    final service = widget.dependencies.service;
    final home =
        widget.dependencies.sessionController.session?.homeSpaceId ?? '';
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (home.isEmpty) {
      messenger.showSnackBar(SnackBar(
          content: Text(context.l10n.openTheAppFromAWorkspace)));
      return;
    }
    try {
      final inHome = await service.fetchSpaceBots(home);
      if (!inHome.any((b) => b.id == bot.id)) {
        await service.addBotToSpace(home, bot.id);
      }
      await navigator.push(MaterialPageRoute<void>(
          builder: (_) => ToolScreen(
              dependencies: widget.dependencies, bot: bot, spaceId: home)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(context.l10n.couldNotOpen(e))));
    }
  }

  Future<void> _chat(Bot bot) async {
    await showAdaptivePanel<void>(
      context,
      AgentChatSheet(
        dependencies: widget.dependencies,
        bot: bot,
      ),
      breakpoint: 720,
      maxWidth: 560,
      maxHeight: 780,
      heightFactor: .92,
    );
  }

  Future<void> _menu(BuildContext anchor, Bot bot) async {
    final l = context.l10n;
    final running = bot.status == 'running';
    final picked = await showButtonMenu<VoidCallback>(anchor, [
      if (bot.isAgent)
        menuItem(() => _chat(bot), AppIcons.chat, l.chat)
      else
        menuItem(() => _openApp(bot), AppIcons.miniApps, l.open),
      menuItem(
        () => bot.isAgent ? _editAgent(bot) : _editTool(bot),
        AppIcons.compose,
        l.edit,
      ),
      if (bot.isAgent)
        menuItem(
          () => _lifecycle(bot, running ? 'stop' : 'start'),
          running ? AppIcons.close : AppIcons.send,
          running ? l.stop : l.start,
        ),
    ]);
    if (mounted) picked?.call();
  }

  Widget _row(Bot bot) => AppRow(
    key: ValueKey(bot.id),
    leading: bot.isAgent
        ? BotAvatar(bot: bot, radius: context.metrics.avatar / 2)
        // An agent's picture is in its form; an app's is changed here.
        : AvatarEditor(
            service: widget.dependencies.service,
            avatar: bot.avatar,
            initials: _initials(bot.name, 'T'),
            radius: context.metrics.avatar / 2,
            subject: context.l10n.appPicture,
            onChanged: (id) => _setAvatar(bot, id),
          ),
    title: bot.name,
    titleDirection: scriptDirectionOf(bot.name),
    subtitle: Text(
      botLine(bot),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context).copyWith(
        color: bot.status == 'failed' ? context.palette.danger : null,
      ),
    ),
    end: Builder(
      builder: (anchor) => RoundAction(
        icon: AppIcons.moreHorizontal,
        iconSize: context.iconSize(20),
        tooltip: context.l10n.more,
        onPressed: () => _menu(anchor, bot),
      ),
    ),
    onTap: () => bot.isAgent ? _chat(bot) : _openApp(bot),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (_loading && _bots.isEmpty) {
      return ListView(
        padding: _padding.copyWith(top: 12),
        children: [for (var i = 0; i < 5; i++) const SkeletonListTile()],
      );
    }
    final words = widget.query.toLowerCase();
    final bots = [
      for (final b in AgentsScreen.shownOf(_bots))
        if (words.isEmpty || b.name.toLowerCase().contains(words)) b,
    ];
    final agents = bots.where((b) => b.isAgent).toList();
    final apps = bots.where((b) => !b.isAgent).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          if (_error != null)
            NothingHere(
              icon: AppIcons.warning,
              title: inlineText(
                context,
                'Your bots did not load',
                'ربات‌های شما بارگیری نشد',
              ),
              text: _error!,
              below: Center(
                child: RowButton(label: l.tryAgain, onPressed: _load),
              ),
            )
          else if (bots.isEmpty)
            words.isNotEmpty
                ? NothingHere(
                    icon: AppIcons.search,
                    title: inlineText(
                      context,
                      'Nothing found',
                      'چیزی پیدا نشد',
                    ),
                  )
                : NothingHere(
                    icon: AppIcons.bot,
                    title: inlineText(
                      context,
                      'No bots of yours yet',
                      'هنوز رباتی نساخته‌اید',
                    ),
                    text: l.spinUpAnAssistantWithIts,
                    below: Center(
                      child: RowButton(
                        label: inlineText(context, 'New agent', 'عامل تازه'),
                        onPressed: () => create('agent'),
                      ),
                    ),
                  ),
          for (final (name, list) in [(l.agents, agents), (l.apps, apps)])
            if (_error == null && list.isNotEmpty) ...[
              SectionTitle(name),
              ListCard(children: [for (final b in list) _row(b)]),
            ],
        ],
      ),
    );
  }
}

/// What a bot is and how it is: "Agent · Running".
String botLine(Bot bot) => [
  bot.isAgent ? appL10n.agent : bot.toolModeLabel,
  if (bot.status.isNotEmpty) statusLabel(bot.status),
].join(' · ');

Color statusColor(BuildContext context, String status) => switch (status) {
      'running' => AppColors.successOf(context),
      'paused' => AppColors.warningOf(context),
      'failed' => AppColors.dangerOf(context),
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };

String statusLabel(String status) => switch (status) {
      'running' => appL10n.running,
      'paused' => appL10n.paused,
      'stopped' => appL10n.stopped,
      'pending' => appL10n.pending,
      'failed' => appL10n.failed,
      _ => status,
    };

/// Soft glowing indicator for live / running state.
///
/// Uses a finite breathe animation (not [AnimationController.repeat]) so
/// widget tests that call [WidgetTester.pumpAndSettle] can complete.
class LiveDot extends StatefulWidget {
  const LiveDot({required this.color, this.size = 7});

  final Color color;
  final double size;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // Two soft breathes, then rest at a lit glow.
    _pulse.forward().then((_) {
      if (!mounted) return;
      _pulse.reverse().then((_) {
        if (!mounted) return;
        _pulse.forward().then((_) {
          if (mounted) _pulse.value = 1;
        });
      });
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_pulse.value);
          return Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: .3 + .4 * t),
                  blurRadius: 3 + 5 * t,
                  spreadRadius: .4 + .8 * t,
                ),
              ],
            ),
          );
        },
      );
}

/// Up to two letters of [name] for an avatar without a picture.
String _initials(String name, String fallback) {
  final parts =
      name.trim().split(RegExp(r'[\s_-]+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return fallback;
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

