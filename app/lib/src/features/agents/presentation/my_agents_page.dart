import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import 'agents_screen.dart';

/// The agents and apps the person made, on two tabs, each with what can be
/// configured or controlled: chat, edit, start and stop, open.
class MyAgentsPage extends StatefulWidget {
  const MyAgentsPage({super.key});

  @override
  State<MyAgentsPage> createState() => _MyAgentsPageState();
}

class _MyAgentsPageState extends State<MyAgentsPage> {
  final _mineKey = GlobalKey<AgentsScreenState>();
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final apps = _tab == 1;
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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: SegmentedTabBar(
              labels: [l.agents, l.apps],
              selectedIndex: _tab,
              onTap: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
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
        ],
      ),
    );
  }
}
