import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../tools/presentation/app_frontend_screen.dart';
import '../../tools/presentation/tool_create_form.dart';
import '../../tools/presentation/tool_screen.dart';
import 'agent_chat_sheet.dart';
import 'agent_create_form.dart';
import 'agent_profile_form.dart';
import 'agent_status.dart';
import 'bot_work.dart';

/// Which of the person's own creations a list shows.
enum MineKind { all, agents, apps }

/// The agents and apps the signed-in person created, as the body of the
/// "Agents & apps" page. They stay editable after they were created.
class AgentsScreen extends ConsumerStatefulWidget {
  const AgentsScreen({super.key, this.query = '', this.padding, this.kind = MineKind.all});

  /// Only the ones with this in their name.
  final String query;

  /// Which kind it shows.
  final MineKind kind;

  /// The edges of the page when null.
  final EdgeInsets? padding;

  /// The bots there is something to do with: a sandbox is part of another.
  static List<Bot> shownOf(List<Bot> bots) => [
    for (final b in bots)
      if (b.isAgent || (b.isTool && !b.isSandbox)) b,
  ];

  @override
  ConsumerState<AgentsScreen> createState() => AgentsScreenState();
}

class AgentsScreenState extends ConsumerState<AgentsScreen> {
  EdgeInsets get _padding => widget.padding ?? EdgeInsets.symmetric(horizontal: context.metrics.gutter);

  late final _work = BotWork(ref.read(tootiServiceProvider), ref.read(myBotsProvider.notifier));

  /// Runs [change] and says how it went; null from it says nothing.
  Future<void> _do(Future<String?> Function() change, {required String Function(Object error) failed}) async {
    try {
      final done = await change();
      if (done != null) say(done);
    } catch (e) {
      say(failed(e));
    }
  }

  /// What a form starts with; null, and said, when it can't be read.
  Future<T?> _read<T>(Future<T> Function() what) async {
    try {
      final value = await what();
      return mounted ? value : null;
    } catch (e) {
      say(appL10n.couldNotLoad2(errorText(e)));
      return null;
    }
  }

  static String _saved(String name) => inLanguage('$name saved', '$name ذخیره شد');
  static String _created(String name) => inLanguage('$name created', '$name ساخته شد');

  /// Makes a new agent, or an app when [what] is 'tool'.
  Future<void> create(String what) => what == 'tool' ? _createTool() : _createAgent();

  Future<void> _createTool() async {
    final draft = await showCreateToolForm(context);
    if (draft == null) return;
    await _do(failed: appL10n.createFailed, () async {
      await _work.createTool(draft);
      return _created(draft.name);
    });
  }

  Future<void> _createAgent() async {
    final form = await showCreateBotForm(context);
    if (form == null) return;
    await _do(failed: appL10n.createFailed, () async {
      await _work.createAgent(form);
      return _created(form.name);
    });
  }

  /// Opens an agent's form filled with how it is configured today and saves
  /// what was changed.
  Future<void> _editAgent(Bot bot) async {
    final before = await _read(() => _work.formOf(bot));
    if (before == null || !mounted) return;
    final after = await showCreateBotForm(context, initial: before);
    if (after == null) return;
    await _do(
      failed: appL10n.saveFailed,
      () async => await _work.saveAgent(bot, before, after) ? _saved(after.name) : null,
    );
  }

  /// An app: its form filled with what it was made from; one made before apps
  /// had one form: its name and description.
  Future<void> _editTool(Bot bot) async {
    if (!bot.isUnifiedTool) return _editProfile(bot);
    final tool = await _read(() => _work.toolOf(bot));
    if (tool == null || !mounted) return;
    if (!tool.editable) return say(context.l10n.onlyTheAppSOwnerCan);
    final changes = await showEditToolForm(context, tool);
    if (changes == null) return;
    await _do(failed: appL10n.saveFailed, () async {
      final saved = await _work.saveTool(bot, changes);
      return _saved(saved.name.isEmpty ? tool.name : saved.name);
    });
  }

  Future<void> _editProfile(Bot bot) async {
    final description = await _read(() => _work.descriptionOf(bot));
    if (description == null || !mounted) return;
    final edited = await showAppForm<(String, String)>(context, ProfileForm(name: bot.name, description: description));
    if (edited == null) return;
    final (name, about) = edited;
    await _do(failed: appL10n.saveFailed, () async {
      await _work.saveProfile(
        bot,
        name: name == bot.name ? null : name,
        description: about == description ? null : about,
      );
      return _saved(name);
    });
  }

  Future<void> _lifecycle(Bot bot, String op) => _do(
    failed: (e) => inLanguage('$op failed: ${errorText(e)}', '${appL10n.dataLoose(op)} انجام نشد: ${errorText(e)}'),
    () async {
      await _work.run(bot, op);
      return null;
    },
  );

  void _openApp(Bot bot) {
    if (bot.isUnifiedTool) {
      _openTool(bot);
      return;
    }
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => AppFrontendScreen(bot: bot)));
  }

  /// An app runs in a space; from here, the owner's home space.
  Future<void> _openTool(Bot bot) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final home = ref.read(sessionProvider).session?.homeSpaceId ?? '';
    if (home.isEmpty) return say(context.l10n.openTheAppFromAWorkspace);
    await _do(failed: appL10n.couldNotOpen, () async {
      await _work.bringTo(home, bot);
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ToolScreen(bot: bot, spaceId: home),
        ),
      );
      return null;
    });
  }

  Future<void> _chat(Bot bot) async {
    await showAdaptivePanel<void>(
      context,
      AgentChatSheet(bot: bot),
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
      menuItem(() => bot.isAgent ? _editAgent(bot) : _editTool(bot), AppIcons.compose, l.edit),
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
            avatar: bot.avatar,
            name: bot.name,
            icon: AppIcons.puzzle,
            size: context.metrics.avatar,
            subject: context.l10n.appPicture,
            onChanged: (id) => _work.setAvatar(bot, id),
          ),
    title: bot.name,
    titleDirection: scriptDirectionOf(bot.name),
    subtitle: Text(
      botLine(bot),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context).copyWith(color: bot.status == 'failed' ? context.palette.danger : null),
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
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mine = ref.watch(myBotsProvider);
    final all = mine.value ?? const <Bot>[];
    final error = mine.isLoading ? null : mine.error;
    if (mine.isLoading && all.isEmpty) {
      return ListView(
        padding: _padding.copyWith(top: 12),
        children: [for (var i = 0; i < 5; i++) const SkeletonListTile()],
      );
    }
    final words = widget.query.toLowerCase();
    final bots = [
      for (final b in AgentsScreen.shownOf(all))
        if ((words.isEmpty || b.name.toLowerCase().contains(words)) &&
            (widget.kind == MineKind.all || b.isAgent == (widget.kind == MineKind.agents)))
          b,
    ];
    final agents = bots.where((b) => b.isAgent).toList();
    final apps = bots.where((b) => !b.isAgent).toList();
    return RefreshIndicator(
      onRefresh: ref.read(myBotsProvider.notifier).refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: [
          if (error != null)
            NothingHere(
              icon: AppIcons.warning,
              title: inlineText(context, 'Your agents and apps did not load', 'عامل‌ها و برنامه‌های شما بارگیری نشد'),
              text: errorText(error),
              below: Center(
                child: RowButton(label: l.tryAgain, onPressed: ref.read(myBotsProvider.notifier).refresh),
              ),
            )
          else if (bots.isEmpty)
            words.isNotEmpty
                ? NothingHere(icon: AppIcons.search, title: inlineText(context, 'Nothing found', 'چیزی پیدا نشد'))
                : NothingHere(
                    icon: widget.kind == MineKind.apps ? AppIcons.miniApps : AppIcons.bot,
                    title: widget.kind == MineKind.apps
                        ? inlineText(context, 'No apps of yours yet', 'هنوز برنامه‌ای نساخته‌اید')
                        : inlineText(context, 'No agents of yours yet', 'هنوز عاملی نساخته‌اید'),
                    text: widget.kind == MineKind.apps ? '' : l.spinUpAnAssistantWithIts,
                    below: Center(
                      child: RowButton(
                        label: widget.kind == MineKind.apps
                            ? inlineText(context, 'New app', 'برنامه‌ی تازه')
                            : inlineText(context, 'New agent', 'عامل تازه'),
                        onPressed: () => create(widget.kind == MineKind.apps ? 'tool' : 'agent'),
                      ),
                    ),
                  ),
          for (final (name, list) in [(l.agents, agents), (l.apps, apps)])
            if (error == null && list.isNotEmpty) ...[
              // One kind on a tab of its own needs no title.
              if (widget.kind == MineKind.all) SectionTitle(name) else SizedBox(height: context.space(8)),
              ListCard(children: [for (final b in list) _row(b)]),
            ],
        ],
      ),
    );
  }
}

/// What an agent or app is and how it is: "Agent · Running".
String botLine(Bot bot) =>
    [bot.isAgent ? appL10n.agent : bot.toolModeLabel, if (bot.status.isNotEmpty) statusLabel(bot.status)].join(' · ');
