import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/skeleton.dart';
import 'admin_editors.dart';
import 'admin_format.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_calls.dart';

/// What every page of the console shares: the answers of the node it shows,
/// the calls it makes, its search, sort and choices, and the live refresh.
///
/// A page is a function that draws from this. Which page belongs to a route is
/// said in `admin_page_content.dart`.
class AdminPageHost extends StatefulWidget {
  const AdminPageHost({
    super.key,
    required this.name,
    required this.page,
    required this.results,
    required this.loading,
    required this.onRefresh,
    this.onLiveRefresh,
    required this.onAction,
    required this.onDirectAction,
    required this.onNavigate,
    this.onQuery,
    this.oauthRedirectUri = '',
  });

  /// The route, as `admin_sections.dart` names it.
  final String name;

  /// Draws that page with what this one holds.
  final Widget Function(AdminPageHostState host) page;
  final Map<String, dynamic> results;
  final bool loading;
  final Future<void> Function() onRefresh;

  /// Periodic refresh used by live pages. It must update the data in place;
  /// falls back to [onRefresh] when not given.
  final Future<void> Function()? onLiveRefresh;
  final AdminAction onAction;
  final AdminDirectAction onDirectAction;
  final ValueChanged<String> onNavigate;

  /// Re-requests one call of the page with extra request fields, e.g. the
  /// period of the finance overview.
  final Future<void> Function(String call, Map<String, dynamic> body)? onQuery;

  /// Where providers send people back after signing in to an MCP server: the
  /// redirect an OAuth client for one has to be created with.
  final String oauthRedirectUri;

  @override
  State<AdminPageHost> createState() => AdminPageHostState();
}

class AdminPageHostState extends State<AdminPageHost> {
  /// A change one of the pages makes to what this one holds.
  void update(VoidCallback change) => setState(change);

  final search = TextEditingController();

  /// A provider picked on a model picker that offers no model for it yet:
  /// shown, but not saved (the node takes a provider only with a model).
  final Map<String, String> pickedProvider = {};
  String filter = 'all';

  /// Which chat reports are listed (the page starts with the open ones).
  String reportStatus = 'open';
  String postReportStatus = 'open';
  String sort = 'created';
  bool ascending = false;
  bool live = true;
  bool advanced = false;
  final selected = <String>{};
  final cpu = <double>[];
  final memory = <double>[];
  Timer? timer;
  bool ticking = false;

  @override
  void initState() {
    super.initState();
    _configureTimer();
    _sampleNode();
  }

  @override
  void didUpdateWidget(covariant AdminPageHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.page) {
      search.clear();
      filter = 'all';
      sort = 'created';
      ascending = false;
      selected.clear();
      live = true;
      _configureTimer();
    }
    // Seed the charts with the first reading; afterwards they advance once
    // per live tick so partial updates of other panels do not add samples.
    if (cpu.isEmpty &&
        !identical(
          oldWidget.results['admin.node_stats'],
          widget.results['admin.node_stats'],
        )) {
      _sampleNode();
    }
  }

  void _configureTimer() {
    timer?.cancel();
    if (widget.name == 'Node · Host' || widget.name == 'Node · Logs') {
      timer = Timer.periodic(
        Duration(seconds: widget.name == 'Node · Logs' ? 3 : 5),
        (_) async {
          if (!mounted || !live || widget.loading || ticking) return;
          ticking = true;
          final page = widget.name;
          try {
            await (widget.onLiveRefresh ?? widget.onRefresh)();
          } finally {
            ticking = false;
          }
          if (mounted && page == widget.name) setState(_sampleNode);
        },
      );
    }
  }

  void _sampleNode() {
    if (widget.name != 'Node · Host') return;
    final resources = asJsonMap(
      asJsonMap(widget.results['admin.node_stats'])['resources'],
    );
    if (resources.isEmpty) return;
    final cores = asJsonNum(resources['cpu_cores'], fallback: 1);
    final load = doubleList(resources['load_avg']);
    cpu.add(
      ((load.isEmpty ? 0 : load.first) / (cores == 0 ? 1 : cores) * 100).clamp(
        0,
        100,
      ),
    );
    memory.add(asJsonNum(resources['mem_used_percent']).clamp(0, 100));
    if (cpu.length > 60) cpu.removeAt(0);
    if (memory.length > 60) memory.removeAt(0);
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading && widget.results.isEmpty) {
      return const SkeletonPage();
    }
    final errors = widget.results.entries
        .where((entry) => asJsonMap(entry.value).containsKey('error'))
        .toList();
    final gutter = context.space(
      MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
    );
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        key: PageStorageKey(widget.name),
        padding: EdgeInsets.fromLTRB(
          gutter,
          context.space(8),
          gutter,
          context.space(48),
        ),
        children: [
          if (errors.isNotEmpty)
            Container(
              margin: context.insets(const EdgeInsets.only(bottom: 16)),
              padding: context.insets(const EdgeInsets.all(16)),
              decoration: ShapeDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                shape: context.style.shape(AppShape.innerOf(context)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    AppIcons.cloudOff,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: AdminText(
                      errors
                          .map(
                            (e) => '${e.key}: ${asJsonMap(e.value)['error']}',
                          )
                          .join('\n'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontSize: context.text.label,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          widget.page(this),
        ],
      ),
    );
  }

  Future<bool> showConfirm(String title, String message, String action) async =>
      await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(AppIcons.circleQuestionMark),
          title: AdminText(title),
          content: AdminText(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: AdminText(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: AdminText(action),
            ),
          ],
        ),
      ) ==
      true;

  Widget heading(String text) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 12)),
    child: AdminText(
      text,
      style: TextStyle(
        fontSize: context.text.heading,
        letterSpacing: -.2,
        fontWeight: context.weight(700),
      ),
    ),
  );

  Widget personCell(
    String name,
    String secondary, {
    IconData? icon,
    String avatar = '',
  }) => Row(
    children: [
      AppAvatar(name, size: 34, icon: icon, avatar: avatar),
      SizedBox(width: context.space(10)),
      Expanded(child: primaryCell(name, secondary)),
    ],
  );

  /// A toolbar whose [actions] sit beside [main] on wide screens and wrap
  /// below it on narrow ones, so neither side gets squeezed.
  Widget toolbar(Widget main, List<Widget> actions) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 640) {
        return Row(
          children: [
            Expanded(child: main),
            for (final action in actions) ...[
              SizedBox(width: context.space(8)),
              action,
            ],
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          main,
          SizedBox(height: context.space(10)),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ],
      );
    },
  );

  /// A list row whose actions trail on wide screens and move under the text
  /// on narrow ones, so the title keeps its width.
  Widget adaptiveTile({
    Widget? leading,
    required Widget title,
    Widget? subtitle,
    required List<Widget> actions,
    EdgeInsetsGeometry? contentPadding,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final buttons = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: context.space(4),
        runSpacing: context.space(4),
        children: actions,
      );
      final wide = constraints.maxWidth >= 560;
      return ListTile(
        contentPadding: contentPadding,
        shape: context.style.shape(AppShape.controlOf(context)),
        leading: leading,
        title: title,
        subtitle: wide || actions.isEmpty
            ? subtitle
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (subtitle != null) subtitle,
                  SizedBox(height: context.space(6)),
                  buttons,
                ],
              ),
        trailing: wide && actions.isNotEmpty ? buttons : null,
      );
    },
  );

  TextStyle muted() => TextStyle(
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    fontSize: context.text.small,
    height: 1.35,
  );
}
