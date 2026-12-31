import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import 'agents_screen.dart';

export 'agent_chat_sheet.dart' show AgentChatSheet;

/// The agents and apps the person made, on two tabs, each with what can be
/// configured or controlled: chat, edit, start and stop, open.
class MyAgentsPage extends StatefulWidget {
  const MyAgentsPage({super.key, this.tab = '', this.onTab});

  /// The tab it is on: `apps`, or the agents for any other word.
  final String tab;

  /// The person went to another tab.
  final ValueChanged<String>? onTab;

  @override
  State<MyAgentsPage> createState() => _MyAgentsPageState();
}

class _MyAgentsPageState extends State<MyAgentsPage> {
  final _mineKey = GlobalKey<AgentsScreenState>();
  late bool _apps = widget.tab == 'apps';

  @override
  void didUpdateWidget(MyAgentsPage old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _apps = widget.tab == 'apps';
  }

  void _pick(bool apps) {
    setState(() => _apps = apps);
    widget.onTab?.call(apps ? 'apps' : '');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final apps = _apps;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(inlineText(context, 'Your agents & apps', 'عامل‌ها و برنامه‌های شما')),
        actions: [
          RoundAction(
            icon: AppIcons.plus,
            tooltip: l.create,
            primary: true,
            onPressed: () => _mineKey.currentState?.create(apps ? 'tool' : 'agent'),
          ),
        ],
      ),
      body: ScrollEdges(
        inset: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
        top: SegmentedTabBar(labels: [l.agents, l.apps], selectedIndex: apps ? 1 : 0, onTap: (i) => _pick(i == 1)),
        child: AgentsScreen(
          key: _mineKey,
          kind: apps ? MineKind.apps : MineKind.agents,
          padding: EdgeInsets.fromLTRB(
            context.metrics.gutter,
            0,
            context.metrics.gutter,
            context.space(24) + MediaQuery.viewPaddingOf(context).bottom,
          ),
        ),
      ),
    );
  }
}
