import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/cache/read_cache.dart';
import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_message.dart';
import 'found/found_sheets.dart' show foundWhen;
import 'found/network_results.dart' show markedText;

/// Searches one chat. What the chat already holds answers while the person types; the network is asked only when they press
/// search. Where it has no search of its own the node reads the chat back a stretch at a time, and the page says how far.
/// The chat goes to the message the person chose, which is also what the page returns.
class ChatSearchScreen extends StatefulWidget {
  const ChatSearchScreen({super.key, required this.repo, required this.api, required this.chatId});
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;

  @override
  State<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends State<ChatSearchScreen> {
  final _field = TextEditingController();

  /// What the network answered, for [_asked]; null before it was asked for the words that stand there.
  List<BridgedMessage> _found = const [];
  String? _asked;
  String _next = '', _error = '';
  int _until = 0, _run = 0;
  bool _busy = false;

  String get _query => _field.text.trim();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _typed(String _) {
    if (_query == _asked) return;
    _run++;
    setState(() {
      _found = const [];
      _asked = null;
      _next = _error = '';
      _until = 0;
      _busy = false;
    });
  }

  Future<void> _search() async {
    final api = widget.api, q = _query;
    if (api is! ChatSearcher || q.isEmpty || _busy) return;
    final run = _run, more = _asked == q;
    if (more && _next.isEmpty && _error.isEmpty) return;
    setState(() {
      _asked = q;
      _busy = true;
      _error = '';
    });
    try {
      final page = await (api as ChatSearcher).searchChat(widget.chatId, q, cursor: _next);
      if (!mounted || run != _run) return;
      setState(() {
        _found = [..._found, ...page.messages];
        _next = page.next;
        if (page.until > 0) _until = page.until;
      });
    } on GatewayException catch (e) {
      if (mounted && run == _run) setState(() => _error = e.message);
    } finally {
      if (mounted && run == _run) setState(() => _busy = false);
    }
  }

  /// The chat's own messages that match, with what the network added, newest first.
  List<BridgedMessage> get _hits {
    final q = _query;
    if (q.isEmpty) return const [];
    final byId = {for (final m in _found) m.id: m};
    for (final m in widget.repo.messagesOf(widget.chatId)) {
      if (!m.redacted && !m.viewOnce && ReadCache.holdsWords('${m.body} ${m.media?.name ?? ''}', q)) byId[m.id] = m;
    }
    return byId.values.toList()..sort((a, b) => b.ts.compareTo(a.ts));
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    return Scaffold(
      appBar: PageAppBar(
        title: Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: AppSpacing.md)),
          child: SoftSearchField(
            key: const ValueKey('chat-search-field'),
            controller: _field,
            autofocus: true,
            dense: true,
            textInputAction: TextInputAction.search,
            hintText: inlineText(context, 'Search in this chat', 'جستجو در این گفتگو'),
            onChanged: _typed,
            onSubmitted: (_) => unawaited(_search()),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.xl)),
          itemCount: hits.length + 1,
          itemBuilder: (context, i) => i < hits.length ? _row(context, hits[i]) : _foot(context, hits.isEmpty),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, BridgedMessage m) {
    final scheme = Theme.of(context).colorScheme;
    final text = m.body.isEmpty ? (m.media?.name ?? '') : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' ');
    return InkWell(
      key: ValueKey('chat-hit-${m.id}'),
      onTap: () {
        widget.repo.goTo(widget.chatId, m);
        Navigator.of(context).pop(m);
      },
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    m.sender.me ? context.l10n.you : m.sender.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                  ),
                ),
                SizedBox(width: context.space(AppSpacing.sm)),
                Text(
                  foundWhen(context, m.ts),
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            SizedBox(height: context.space(2)),
            SizedBox(
              width: double.infinity,
              child: markedText(
                context,
                text,
                _query,
                maxLines: 3,
                style: TextStyle(fontSize: context.text.label, height: 1.35, color: scheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What stands under the answers: how far the search went and the way to go on, or why there is nothing.
  Widget _foot(BuildContext context, bool empty) {
    final q = _query;
    if (q.isEmpty) return const SizedBox.shrink();
    if (_busy) {
      return Padding(
        padding: context.insets(const EdgeInsets.all(AppSpacing.lg)),
        child: const Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final asked = _asked == q;
    final note = _error.isNotEmpty
        ? _error
        : !asked
        ? (empty
              ? inlineText(context, 'Nothing in the messages shown so far.', 'در پیام‌هایی که تا اینجا آمده چیزی نیست.')
              : inlineText(context, 'From the messages shown so far.', 'از پیام‌هایی که تا اینجا آمده.'))
        : _next.isNotEmpty && _until > 0
        ? inlineText(
            context,
            'Looked back to ${foundWhen(context, _until)}.',
            'تا ${foundWhen(context, _until)} جستجو شد.',
          )
        : empty
        ? inlineText(context, 'No messages with “$q”.', 'پیامی با «$q» نیست.')
        : '';
    final action = _error.isNotEmpty
        ? context.l10n.tryAgain
        : !asked
        ? inlineText(context, 'Search the whole chat', 'جستجو در همه‌ی گفتگو')
        : _next.isEmpty
        ? ''
        : _until > 0
        ? inlineText(context, 'Search older messages', 'جستجو در پیام‌های قدیمی‌تر')
        : inlineText(context, 'Show more', 'بیشتر');
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0)),
      child: Column(
        children: [
          if (note.isNotEmpty)
            Text(
              note,
              key: const ValueKey('chat-search-note'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.label, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          if (action.isNotEmpty && widget.api is ChatSearcher)
            TextButton(
              key: const ValueKey('chat-search-more'),
              onPressed: () => unawaited(_search()),
              child: Text(action),
            ),
        ],
      ),
    );
  }
}
