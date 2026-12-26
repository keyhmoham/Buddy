import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/found/found_sheets.dart';
import '../../messengers/presentation/found/network_results.dart';
import '../../messengers/presentation/found/network_search.dart';
import '../../messengers/presentation/network_mark.dart';
import '../../messengers/presentation/row_avatar.dart';
import 'explore_result_rows.dart';
import '../../../domain/models/found_at.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../messengers/presentation/found/found_page.dart';

/// The channels and groups of the person's messengers: what is popular, the
/// feeds, and those they are in.
class ChannelsPage extends StatefulWidget {
  const ChannelsPage({
    super.key,
    required this.dependencies,
    required this.choices,
  });

  final AppDependencies dependencies;

  /// The search of Explore, whose choice of networks this page follows.
  final NetworkSearch choices;

  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  static const _feeds = {FindKinds.feeds, FindKinds.packs};
  static const _rooms = {
    FindKinds.channels,
    FindKinds.groups,
    FindKinds.servers,
  };
  static const _kinds = {..._rooms, ..._feeds, FindKinds.joined};
  static const _few = 5;

  final _query = TextEditingController();
  late final _search = NetworkSearch(
    widget.choices.repo,
    widget.choices.finder,
    choices: widget.choices,
  );
  late final _actions = foundActions(widget.dependencies, _search);
  final _open = <String>{};
  String? _opening;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.choices.restored.then((_) {
        if (mounted) _search.look('', _kinds);
      }),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _show(FoundAt f) async {
    if (_opening != null) return;
    setState(() => _opening = f.hit.id);
    try {
      await _actions.open(context, f);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => inlineText(context, en, fa);
    return Scaffold(
      appBar: PageAppBar(
        title: Text(t('Channels', 'کانال‌ها')),
        actions: [
          ListenableBuilder(
            listenable: widget.choices,
            builder: (context, _) => RoundAction(
              icon: AppIcons.filter,
              tooltip: t('Where to search', 'کجا جستجو شود'),
              dot: widget.choices.chosen,
              onPressed: () => unawaited(
                showAppSheet<void>(
                  context,
                  SourcesSheet(
                    search: widget.choices,
                    dependencies: widget.dependencies,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.metrics.gutter,
            ),
            child: SoftSearchField(
              controller: _query,
              hintText: t(
                'Search channels and groups',
                'جستجوی کانال‌ها و گروه‌ها',
              ),
              textInputAction: TextInputAction.search,
              onChanged: (v) {
                _open.clear();
                _search.look(v, _kinds);
              },
              onSubmitted: (_) => _search.submit(),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _search,
                widget.choices.repo,
              ]),
              builder: (context, _) => ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  context.metrics.gutter,
                  0,
                  context.metrics.gutter,
                  context.space(24) + MediaQuery.paddingOf(context).bottom,
                ),
                children: _body(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    String t(String en, String fa) => inlineText(context, en, fa);
    final q = _query.text.trim();
    final rooms = <FoundAt>[], joined = <FoundAt>[];
    for (final f in _search.hitsOf(_rooms)) {
      (f.hit.joined ? joined : rooms).add(f);
    }
    joined.addAll(_search.hitsOf({FindKinds.joined}));
    final feeds = _search.hitsOf(_feeds);
    final networks = {for (final f in feeds) networkName(f.source.platform)};
    final known = {for (final f in joined) f.hit.chatId};
    final mine = [
      for (final c in widget.choices.repo.chats)
        if (c.kind == 'channel' &&
            !known.contains(c.id) &&
            c.title.toLowerCase().contains(q.toLowerCase()))
          c,
    ];
    final inThem = <Object>[...mine, ...joined];
    final slots = _search.slotsOf(_kinds);
    final failed = <String, List<FindSlot>>{
      for (final s in slots)
        if (s.state == FindState.failed) s.source.key: const [],
    };
    for (final s in slots) {
      if (s.state == FindState.failed) {
        failed[s.source.key] = [...failed[s.source.key]!, s];
      }
    }
    final waiting = q.isNotEmpty && _search.submitted != q;
    final nothing = rooms.isEmpty && feeds.isEmpty && inThem.isEmpty;
    return [
      if (waiting)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 12)),
          child: SearchNetworksRow(
            query: q,
            search: _search,
            dependencies: widget.dependencies,
          ),
        ),
      ..._section(
        q.isEmpty
            ? t('Popular', 'محبوب')
            : t('Channels and groups', 'کانال‌ها و گروه‌ها'),
        rooms,
        slots.where((s) => _rooms.contains(s.offer.kind)),
      ),
      ..._section(
        networks.length == 1
            ? t('${networks.single} feeds', 'فیدهای ${networks.single}')
            : t('Feeds', 'فیدها'),
        feeds,
        slots.where((s) => _feeds.contains(s.offer.kind)),
      ),
      ..._section(t('You are in', 'عضو هستید'), inThem, const []),
      if (nothing && _search.busy)
        const RowSkeleton()
      else if (nothing && !waiting && failed.isEmpty)
        NothingHere(
          icon: AppIcons.megaphone,
          title: q.isEmpty
              ? t('No channels to show', 'کانالی برای نمایش نیست')
              : t('No results for “$q”.', 'نتیجه‌ای برای «$q» نبود.'),
          text: q.isEmpty
              ? t(
                  'Channels come from the messengers you connect.',
                  'کانال‌ها از پیام‌رسان‌هایی می‌آیند که وصل می‌کنید.',
                )
              : '',
        ),
      if (failed.isNotEmpty)
        FindFailures(
          failed: failed.values.toList(),
          onRetry: (l) => l.forEach(_search.retry),
        ),
    ];
  }

  List<Widget> _section(
    String title,
    List<Object> all,
    Iterable<FindSlot> slots,
  ) {
    if (all.isEmpty) return const [];
    final open = _open.contains(title);
    final later = [
      for (final s in slots)
        if (s.next.isNotEmpty) s,
    ];
    return [
      SectionTitle(title),
      ListCard(
        children: [for (final a in open ? all : all.take(_few)) _row(a)],
      ),
      if (open ? later.isNotEmpty : all.length > _few || later.isNotEmpty)
        ShowMore(
          busy: later.any((s) => s.loadingMore),
          onTap: () {
            if (open || all.length <= _few) later.forEach(_search.more);
            setState(() => _open.add(title));
          },
        ),
    ];
  }

  Widget _row(Object a) {
    if (a is BridgedChat) {
      final chat = summaryOfBridged(
        a,
        imageUrl: widget.choices.repo.api.mediaUrlNow(a.avatar) ?? '',
      );
      return AppRow(
        key: ValueKey('in-${a.id}'),
        leading: WithNetwork(
          network: a.platform,
          child: ChatAvatar(chat: chat, size: context.metrics.avatar),
        ),
        title: a.title,
        subtitle: Text(
          a.members > 0
              ? membersLine(
                  context,
                  FindKinds.channels,
                  a.members,
                  platform: a.platform,
                )
              : networkName(a.platform),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppRow.subtitleStyle(context),
        ),
        end: const RowArrow(),
        onTap: () => unawaited(AppRoutes.current.openChat(context, widget.dependencies, chat)),
      );
    }
    final f = a as FoundAt;
    return FoundRow(
      key: ValueKey('channel-${f.source.key}-${f.hit.kind}-${f.hit.id}'),
      found: f,
      actions: _actions,
      query: _query.text.trim(),
      brief: true,
      busy: _opening == f.hit.id,
      onTap: () => unawaited(_show(f)),
    );
  }
}
