import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../tools/presentation/app_frontend_screen.dart';
import '../../tools/presentation/tool_create_form.dart';
import '../../tools/presentation/tool_screen.dart';
import 'agent_chat_sheet.dart';
import 'agent_create_form.dart';
import 'agent_profile_form.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';
import 'agent_status.dart';
import 'agents_model.dart';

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

  late final _model = AgentsModel(
    widget.dependencies.service,
    onChanged: () => widget.onChanged?.call(),
  )..load();

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _say(String words) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(words)));
  }

  /// Runs [change] and says how it went; null from it says nothing.
  Future<void> _do(
    Future<String?> Function() change, {
    required String Function(Object error) failed,
  }) async {
    try {
      final done = await change();
      if (done != null) _say(done);
    } catch (e) {
      _say(failed(e));
    }
  }

  /// What a form starts with; null, and said, when it can't be read.
  Future<T?> _read<T>(Future<T> Function() what) async {
    try {
      final value = await what();
      return mounted ? value : null;
    } catch (e) {
      _say(appL10n.couldNotLoad2(e));
      return null;
    }
  }

  static String _saved(String name) =>
      inLanguage('$name saved', '$name ذخیره شد');
  static String _created(String name) =>
      inLanguage('$name created', '$name ساخته شد');

  /// Makes a new agent, or an app when [what] is 'tool'.
  Future<void> create(String what) =>
      what == 'tool' ? _createTool() : _createAgent();

  Future<void> _createTool() async {
    final draft = await showCreateToolForm(context);
    if (draft == null) return;
    await _do(failed: appL10n.createFailed, () async {
      await _model.createTool(draft);
      return _created(draft.name);
    });
  }

  Future<void> _createAgent() async {
    final form = await showCreateBotForm(
      context,
      loadLlmCatalog: _model.service.fetchLlmCatalog,
    );
    if (form == null) return;
    await _do(failed: appL10n.createFailed, () async {
      await _model.createAgent(form);
      return _created(form.name);
    });
  }

  /// Opens an agent's form filled with how it is configured today and saves
  /// what was changed.
  Future<void> _editAgent(Bot bot) async {
    final before = await _read(() => _model.formOf(bot));
    if (before == null || !mounted) return;
    final after = await showEditBotForm(
      context,
      initial: before,
      loadLlmCatalog: _model.service.fetchLlmCatalog,
    );
    if (after == null) return;
    await _do(
      failed: appL10n.saveFailed,
      () async => await _model.saveAgent(bot, before, after)
          ? _saved(after.name)
          : null,
    );
  }

  /// An app: its form filled with what it was made from; one made before apps
  /// had one form: its name and description.
  Future<void> _editTool(Bot bot) async {
    if (!bot.isUnifiedTool) return _editProfile(bot);
    final tool = await _read(() => _model.toolOf(bot));
    if (tool == null || !mounted) return;
    if (!tool.editable) return _say(context.l10n.onlyTheAppSOwnerCan);
    final changes = await showEditToolForm(context, tool);
    if (changes == null) return;
    await _do(failed: appL10n.saveFailed, () async {
      final saved = await _model.saveTool(bot, changes);
      return _saved(saved.name.isEmpty ? tool.name : saved.name);
    });
  }

  Future<void> _editProfile(Bot bot) async {
    final description = await _read(() => _model.descriptionOf(bot));
    if (description == null || !mounted) return;
    final edited = await showAppForm<(String, String)>(
      context,
      ProfileForm(name: bot.name, description: description),
    );
    if (edited == null) return;
    final (name, about) = edited;
    await _do(failed: appL10n.saveFailed, () async {
      await _model.saveProfile(
        bot,
        name: name == bot.name ? null : name,
        description: about == description ? null : about,
      );
      return _saved(name);
    });
  }

  Future<void> _lifecycle(Bot bot, String op) => _do(
    failed: (e) =>
        inLanguage('$op failed: $e', '${appL10n.dataLoose(op)} انجام نشد: $e'),
    () async {
      await _model.run(bot, op);
      return null;
    },
  );

  void _openApp(Bot bot) {
    if (bot.isUnifiedTool) {
      _openTool(bot);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            AppFrontendScreen(dependencies: widget.dependencies, bot: bot)));
  }

  /// An app runs in a space; from here, the owner's home space.
  Future<void> _openTool(Bot bot) async {
    final deps = widget.dependencies, navigator = Navigator.of(context);
    final home = deps.sessionController.session?.homeSpaceId ?? '';
    if (home.isEmpty) return _say(context.l10n.openTheAppFromAWorkspace);
    await _do(failed: appL10n.couldNotOpen, () async {
      await _model.bringTo(home, bot);
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ToolScreen(dependencies: deps, bot: bot, spaceId: home),
        ),
      );
      return null;
    });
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
        ? BotAvatar(bot: bot, size: context.metrics.avatar)
        // An agent's picture is in its form; an app's is changed here.
        : AvatarEditor(
            service: widget.dependencies.service,
            avatar: bot.avatar,
            name: bot.name,
            icon: AppIcons.puzzle,
            size: context.metrics.avatar,
            subject: context.l10n.appPicture,
            onChanged: (id) => _model.setAvatar(bot, id)),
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
        iconSize: 20,
        tooltip: context.l10n.more,
        onPressed: () => _menu(anchor, bot),
      ),
    ),
    onTap: () => bot.isAgent ? _chat(bot) : _openApp(bot),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => _list(context),
  );

  Widget _list(BuildContext context) {
    final l = context.l10n;
    if (_model.loading && _model.bots.isEmpty) {
      return ListView(
        padding: _padding.copyWith(top: 12),
        children: [for (var i = 0; i < 5; i++) const SkeletonListTile()],
      );
    }
    final words = widget.query.toLowerCase();
    final bots = [
      for (final b in AgentsScreen.shownOf(_model.bots))
        if (words.isEmpty || b.name.toLowerCase().contains(words)) b,
    ];
    final agents = bots.where((b) => b.isAgent).toList();
    final apps = bots.where((b) => !b.isAgent).toList();
    return RefreshIndicator(
      onRefresh: _model.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          if (_model.error != null)
            NothingHere(
              icon: AppIcons.warning,
              title: inlineText(
                context,
                'Your bots did not load',
                'ربات‌های شما بارگیری نشد',
              ),
              text: _model.error!,
              below: Center(
                child: RowButton(label: l.tryAgain, onPressed: _model.load),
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
            if (_model.error == null && list.isNotEmpty) ...[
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

