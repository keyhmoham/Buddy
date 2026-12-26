import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/messenger_group.dart';
import '../../../domain/models/messenger_login.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../messengers/presentation/network_mark.dart';
import '../../messengers/presentation/new_messenger_chat.dart';
import '../../messengers/presentation/row_avatar.dart';

/// Picks who to start a direct chat with: a person or agent found by @handle,
/// or one of the account's own agents. Pops with the chosen account id.
class NewChatPage extends StatefulWidget {
  const NewChatPage({required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  final _query = TextEditingController();
  List<AccountSummary> _results = const [];
  List<Bot> _foundAgents = const [];
  List<Bot> _agents = const [];
  // People of the connected messengers who match, with the network each is on.
  List<({MessengerPlatform platform, PersonRef who})> _network = const [];
  Timer? _debounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    widget.dependencies.service
        .fetchBots()
        .then((bots) {
          if (mounted)
            setState(
              () => _agents = bots
                  .where((b) => b.isAgent && !b.isBuiltin)
                  .toList(),
            );
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final q = text.trim().replaceFirst(RegExp(r'^@+'), '');
      if (q.isEmpty) {
        if (mounted) {
          setState(() {
            _results = const [];
            _foundAgents = const [];
            _network = const [];
          });
        }
        return;
      }
      setState(() => _searching = true);
      try {
        // People and agents are searched apart: users.search only ever
        // returns people, and apps are not chat partners.
        final service = widget.dependencies.service;
        final found = await service.searchUsers(q, limit: 12);
        final bots = await service
            .searchBots(q, kind: 'agent', limit: 12)
            .catchError((_) => <Map<String, dynamic>>[]);
        final me = widget.dependencies.sessionController.session?.accountId;
        final mine = {for (final b in _agents) b.id};
        final onNetworks = await _searchNetworks(q);
        if (mounted) {
          setState(() {
            _network = onNetworks;
            _results = found.where((a) => a.id != me).toList();
            _foundAgents = bots
                .map(Bot.fromJson)
                .where((b) => !b.isBuiltin && !mine.contains(b.id))
                .toList();
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _results = const [];
            _foundAgents = const [];
          });
        }
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  /// The networks the person can start a chat on.
  List<MessengerPlatform> get _networks => [
    for (final p
        in widget.dependencies.messengers?.platforms ??
            const <MessengerPlatform>[])
      if (p.startChat.supported && p.logins.isNotEmpty) p,
  ];

  Future<List<({MessengerPlatform platform, PersonRef who})>> _searchNetworks(
    String q,
  ) async {
    final api = widget.dependencies.messengerApi;
    if (api == null || q.length < 2) return const [];
    final all = await Future.wait([
      for (final p in _networks)
        api
            .searchPeople(p.id, p.logins.first.id, q)
            .then((r) => [for (final w in r.take(5)) (platform: p, who: w)])
            .catchError(
              (_) => <({MessengerPlatform platform, PersonRef who})>[],
            ),
    ]);
    return [for (final l in all) ...l];
  }

  /// The account a chat with an agent is opened with.
  static String _accountOf(Bot b) =>
      b.accountId.isNotEmpty ? b.accountId : b.id;

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => inlineText(context, en, fa);
    void pick(Object? who) => Navigator.of(context).pop(who);
    final raw = _query.text.trim();
    final pastedId = RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(raw);
    final agents = raw.isEmpty
        ? _agents
        : _agents
              .where((b) => b.name.toLowerCase().contains(raw.toLowerCase()))
              .toList();
    final people = [
      if (pastedId)
        _PickRow(
          leading: const IconTile(AppIcons.hash),
          title: context.l10n.account2(raw),
          subtitle: context.l10n.startAChatWithThisAccount,
          onTap: () => pick(raw),
        ),
      for (final r in _results)
        _PickRow(
          leading: AvatarPicture(
            avatar: r.avatar,
            size: context.metrics.avatar,
            fallback: LetterTile(r.handle),
          ),
          title: '@${r.handle}',
          subtitle: context.l10n.person,
          onTap: () => pick(r.id),
        ),
      for (final n in _network)
        _PickRow(
          leading: RowAvatar(
            name: n.who.label,
            url: widget.dependencies.messengerApi?.mediaUrlNow(n.who.avatar),
            network: n.platform.id,
          ),
          title: n.who.label,
          subtitle: n.platform.name,
          onTap: () => pick(
            NewChatPick(n.platform, n.platform.logins.first.id, n.who.id),
          ),
        ),
    ];
    // What was typed can be a number or a name the network knows, though it is
    // in nobody's list.
    final byName = [
      if (raw.length >= 3 && !pastedId)
        for (final p in _networks)
          _PickRow(
            leading: NetworkMark(network: p.id, size: context.metrics.avatar),
            title: raw,
            subtitle: t(
              'Open on ${context.l10n.data(p.name)}',
              'باز کردن در ${context.l10n.data(p.name)}',
            ),
            onTap: () => pick(NewChatPick(p, p.logins.first.id, raw)),
          ),
    ];
    Widget agent(Bot b) => _PickRow(
      leading: BotAvatar(bot: b, radius: context.metrics.avatar / 2, ring: false),
      title: b.name,
      subtitle: context.l10n.agent,
      onTap: () => pick(_accountOf(b)),
    );
    final nothing =
        raw.isNotEmpty &&
        !_searching &&
        people.isEmpty &&
        byName.isEmpty &&
        _foundAgents.isEmpty &&
        agents.isEmpty;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(context.l10n.newChat),
        leading: BackButton(onPressed: () => Navigator.of(context).pop()),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: SoftSearchField(
              controller: _query,
              autofocus: true,
              hintText: context.l10n.searchPeopleAndAgentsByHandle,
              onChanged: (v) {
                setState(() {});
                _search(v);
              },
              trailing: _searching
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.metrics.gutter,
                0,
                context.metrics.gutter,
                context.space(24) + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (people.isNotEmpty) ...[
                  SectionTitle(t('People', 'افراد')),
                  ListCard(children: people),
                ],
                if (byName.isNotEmpty) ...[
                  SectionTitle(
                    t('By this name or number', 'با همین نام یا شماره'),
                  ),
                  ListCard(children: byName),
                ],
                if (_foundAgents.isNotEmpty) ...[
                  SectionTitle(t('Agents', 'عامل‌ها')),
                  ListCard(children: [..._foundAgents.map(agent)]),
                ],
                if (agents.isNotEmpty) ...[
                  SectionTitle(context.l10n.yourAgents),
                  ListCard(children: [...agents.map(agent)]),
                ],
                if (nothing)
                  NothingHere(
                    icon: AppIcons.userRoundSearch,
                    title: context.l10n.nobodyFoundFor(raw),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final Widget leading;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppRow(
    leading: leading,
    title: title,
    subtitle: Text(
      subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context),
    ),
    onTap: onTap,
  );
}
