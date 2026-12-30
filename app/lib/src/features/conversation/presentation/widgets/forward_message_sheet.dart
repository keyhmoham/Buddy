import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/local_messenger/room_sync.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/messengers.dart';
import '../../../../data/repositories/my_places.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/app_inputs.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_empty.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/sheet_body.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../shared/widgets/chat_avatar.dart';
import '../../../../shared/widgets/network_mark.dart';
import '../../forwarding/forward_dispatch.dart';
import '../room_chat_actions.dart';

/// Opens the one place a message is forwarded from: a picker of every chat the person has, Decillion's and each connected
/// messenger's, for one message or several ([messages]). The person may add a note and hide the sender's name. Returns how many
/// destinations received it.
Future<int?> showForwardMessageSheet(
  BuildContext context, {
  RoomMessage? message,
  List<RoomMessage> messages = const [],
  String fromName = '',
  Map<String, String> names = const {},
  ForwardOrigin? origin,
  RoomChatActions? actions,
  String excludeSpaceId = '',
  String excludeRoomId = '',
}) {
  final all = [...messages, ?message];
  return showAdaptivePanel<int>(
    context,
    ForwardMessageSheet(
      messages: all,
      names: {for (final m in all) m.id: names[m.id] ?? fromName},
      origin: origin,
      actions: actions,
      excludeSpaceId: excludeSpaceId,
      excludeRoomId: excludeRoomId,
    ),
    breakpoint: 720,
    maxWidth: 520,
    maxHeight: 760,
    heightFactor: .9,
  );
}

/// Body sent when forwarding [message], with optional [note] and attribution.
@visibleForTesting
String forwardedMessageBody(RoomMessage message, {String fromName = '', String note = ''}) {
  final who = fromName.trim();
  final attribution = who.isEmpty ? appL10n.forwardedMessage : appL10n.forwardedFrom(_escapeMd(who));
  final original = message.body.trim();
  final core = original.isEmpty ? attribution : '$attribution\n\n$original';
  final n = note.trim();
  return n.isEmpty ? core : '$n\n\n$core';
}

String _escapeMd(String text) => text.replaceAll(r'\', r'\\').replaceAll('*', r'\*').replaceAll('_', r'\_');

class ForwardMessageSheet extends ConsumerStatefulWidget {
  const ForwardMessageSheet({
    super.key,
    required this.messages,
    this.names = const {},
    this.origin,
    this.actions,
    this.excludeSpaceId = '',
    this.excludeRoomId = '',
  });
  final List<RoomMessage> messages;
  final Map<String, String> names;
  final ForwardOrigin? origin;
  final RoomChatActions? actions;
  final String excludeSpaceId;
  final String excludeRoomId;

  @override
  ConsumerState<ForwardMessageSheet> createState() => _ForwardMessageSheetState();
}

class _ForwardMessageSheetState extends ConsumerState<ForwardMessageSheet> {
  final _selected = <String>{};
  final _query = TextEditingController();
  final _note = TextEditingController();
  bool _sending = false;
  bool _hideSender = false;

  /// The filter: empty for every chat, `decillion`, or a network's id.
  String _filter = '';

  RoomMessage get message => widget.messages.first;

  @override
  void dispose() {
    _query.dispose();
    _note.dispose();
    super.dispose();
  }

  /// The chats [chats] that this message can go to.
  List<ChatSummary> _open(List<ChatSummary>? chats) => [
    for (final c in chats ?? const <ChatSummary>[])
      if (c.canSend && !(c.spaceId == widget.excludeSpaceId && c.roomId == widget.excludeRoomId)) c,
  ];

  /// The messenger chats the person may write in, newest first. A chat that runs on this device is offered only from a chat
  /// that does too, or from a Decillion chat (the node cannot reach it).
  List<BridgedChat> _messengerChats() {
    final repo = ref.read(messengersProvider);
    final from = widget.origin?.chat;
    final fromLocal = from != null && isLocalChat(from.id);
    return [
      for (final c in repo?.chats ?? const <BridgedChat>[])
        if (c.id != from?.id && !c.blocked && !c.caps.noSend && (from == null || isLocalChat(c.id) == fromLocal)) c,
    ]..sort((a, b) => b.activityAt.compareTo(a.activityAt));
  }

  List<ForwardTarget> _targets() {
    final rooms = _open(ref.watch(directChatsProvider).value);
    final messengers = _messengerChats();
    return [
      if (_filter.isEmpty || _filter == 'decillion')
        for (final c in rooms) ForwardTarget.room(c),
      for (final c in messengers)
        if (_filter.isEmpty || canonicalNetwork(c.platform) == _filter) ForwardTarget.messenger(c),
    ];
  }

  String get _q => _query.text.trim().toLowerCase();

  List<ForwardTarget> get _visible => [
    for (final t in _targets())
      if (_q.isEmpty || _haystack(t).contains(_q)) t,
  ];

  String _haystack(ForwardTarget t) => t.room != null
      ? '${t.room!.title} ${t.room!.spaceName} ${t.room!.peer?.handle ?? ''}'.toLowerCase()
      : '${t.messenger!.title} ${networkName(t.messenger!.platform)}'.toLowerCase();

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    setState(() => _sending = true);
    final targets = [
      for (final t in [
        for (final c in _open(ref.read(directChatsProvider).value)) ForwardTarget.room(c),
        for (final c in _messengerChats()) ForwardTarget.messenger(c),
      ])
        if (_selected.contains(t.key)) t,
    ];
    final messages = [...widget.messages]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final report = await runForward(
      ForwardRequest(
        messages: messages,
        targets: targets,
        names: widget.names,
        origin: widget.origin,
        note: _note.text,
        hideSender: _hideSender,
      ),
      service: ref.read(tootiServiceProvider),
      messengers: ref.read(messengersProvider),
      actions: widget.actions,
    );
    if (!mounted) return;
    final messenger = context.messenger;
    final failed = report.failed.length;
    if (failed == 0) {
      Navigator.pop(context, report.done);
      messenger(report.done == 1 ? context.l10n.forwarded : context.l10n.forwardedToChats(report.done));
      if (report.skipped > 0) messenger(context.l10n.forwardSkippedCount(report.skipped));
    } else {
      // The chats that took it stay done; the ones that did not stay picked, so one tap tries them again.
      setState(() {
        _sending = false;
        final bad = {for (final f in report.failed) f.target.key};
        _selected.retainWhere(bad.contains);
      });
      messenger(
        report.done == 0 ? context.l10n.couldNotForwardTheMessage : context.l10n.forwardedToFailed(report.done, failed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(messengersProvider);
    // The messenger chats change as the node tells of them; the rows follow.
    return ListenableBuilder(listenable: repo ?? _none, builder: (context, _) => _sheet(context));
  }

  static final _none = ValueNotifier<int>(0);

  /// The networks the person has chats on, for the filter, in the order of their newest chat.
  List<String> _networks() {
    final seen = <String>[];
    for (final c in _messengerChats()) {
      final n = canonicalNetwork(c.platform);
      if (!seen.contains(n)) seen.add(n);
    }
    return seen;
  }

  Widget _filterBar() {
    final networks = _networks();
    if (networks.isEmpty) return const SizedBox.shrink();
    final keys = ['', 'decillion', ...networks];
    final labels = [context.l10n.all, context.l10n.forwardDecillionFilter(Brand.shown), for (final n in networks) networkName(n)];
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
      child: SegmentedTabBar(
        key: const ValueKey('forward-filter'),
        labels: labels,
        compact: true,
        alignment: AlignmentDirectional.centerStart,
        selectedIndex: keys.contains(_filter) ? keys.indexOf(_filter) : 0,
        onTap: (i) => setState(() => _filter = keys[i]),
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    final read = ref.watch(directChatsProvider);
    final chats = _visible;
    // The adaptive panel hosting this body paints the surface.
    return Material(
      color: Colors.transparent,
      child: SheetBody(
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 8, 16, 4)),
              child: PanelHeader(title: context.l10n.forwardTo, onClose: () => Navigator.pop(context)),
            ),
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 10)),
              child: _Preview(
                message: message,
                count: widget.messages.length,
                fromName: widget.names[message.id] ?? '',
                headers: ref.watch(tootiServiceProvider).authHeaders(),
                resolveUrl: ref.watch(tootiServiceProvider).resolveContentUrl,
              ),
            ),
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 8)),
              child: SoftSearchField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                hintText: context.l10n.searchChats,
              ),
            ),
            _filterBar(),
          ],
        ),
        body: read.isLoading && !read.hasValue && _messengerChats().isEmpty
            ? Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: const Column(children: [SkeletonListTile(), SkeletonListTile(), SkeletonListTile()]),
              )
            : read.hasError && !read.hasValue && _messengerChats().isEmpty
            ? Center(
                child: SettingsError(
                  context.l10n.chatsCouldNotBeLoaded,
                  onRetry: () => ref.invalidate(directChatsProvider),
                ),
              )
            : chats.isEmpty
            ? PanelEmpty(
                icon: AppIcons.chat,
                title: _q.isEmpty
                    ? context.l10n.noOtherChatsToForwardTo
                    : context.l10n.noChatMatches(_query.text.trim()),
                message: '',
              )
            : CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 12)),
                    sliver: SliverListCard(
                      itemCount: chats.length,
                      itemBuilder: (context, i) {
                        final t = chats[i];
                        void toggle() => setState(() {
                          if (!_selected.remove(t.key)) _selected.add(t.key);
                        });
                        if (t.messenger != null) {
                          return _MessengerRow(chat: t.messenger!, selected: _selected.contains(t.key), onTap: toggle);
                        }
                        return _ChatRow(
                          chat: t.room!,
                          selected: _selected.contains(t.key),
                          userId: ref.read(sessionProvider).session?.accountId ?? '',
                          onTap: toggle,
                        );
                      },
                    ),
                  ),
                ],
              ),
        bottom: _bottomBar(),
      ),
    );
  }

  Widget _bottomBar() => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 14)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_selected.isNotEmpty) ...[
          AppTextField(
            controller: _note,
            hint: context.l10n.addAMessageOptional,
            maxLines: 3,
            capitals: TextCapitalization.sentences,
          ),
          SizedBox(height: context.space(10)),
          AppSwitchCard(
            key: const ValueKey('forward-hide-name'),
            icon: AppIcons.eyeOff,
            title: context.l10n.forwardHideName,
            subtitle: context.l10n.forwardHideNameHint,
            value: _hideSender,
            onChanged: (v) => setState(() => _hideSender = v),
          ),
          SizedBox(height: context.space(10)),
        ],
        FilledButton(
          onPressed: _selected.isEmpty || _sending ? null : _send,
          child: Text(
            _sending
                ? context.l10n.sending
                : _selected.isEmpty
                ? context.l10n.pickOneOrMoreChats
                : localDigits(context, '${context.l10n.forward} · ${_selected.length}'),
          ),
        ),
      ],
    ),
  );
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.message,
    required this.fromName,
    required this.headers,
    this.resolveUrl,
    this.count = 1,
  });

  final RoomMessage message;
  final int count;
  final String fromName;
  final Map<String, String> headers;
  final String Function(String url)? resolveUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final who = fromName.trim().isEmpty ? context.l10n.someone : fromName.trim();
    final body = message.body.trim();
    final files = message.attachments.length;
    return Container(
      padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 10)),
      decoration: context.surfaceDecoration(
        SurfaceRole.inset,
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.forwardTo, size: context.iconSize(16), color: scheme.primary),
              SizedBox(width: context.space(6)),
              Expanded(
                child: Text(
                  context.l10n.from(who),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.small,
                    fontWeight: context.weight(700),
                    color: scheme.primary,
                  ),
                ),
              ),
              if (count > 1)
                Text(
                  context.l10n.messagesCountPlural(count),
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                )
              else if (files > 0)
                Text(
                  files == 1 ? context.l10n.n1File : '$files files',
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
            ],
          ),
          if (body.isNotEmpty) ...[
            SizedBox(height: context.space(6)),
            DefaultTextStyle.merge(
              style: TextStyle(fontSize: context.text.label, height: 1.35, color: scheme.onSurface),
              child: RichPostContent(body, headers: headers, resolveUrl: resolveUrl),
            ),
          ] else if (files > 0)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 6)),
              child: Text(
                context.l10n.attachment,
                style: TextStyle(
                  fontSize: context.text.label,
                  fontStyle: FontStyle.italic,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.chat, required this.selected, required this.onTap, this.userId = ''});

  final ChatSummary chat;
  final bool selected;
  final VoidCallback onTap;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final subtitle = chat.saved
        ? context.l10n.yourAssistant
        : chat.direct
        ? (chat.peer?.isAgent ?? false)
              ? context.l10n.agent
              : (chat.peer?.handle.isNotEmpty ?? false)
              ? '@${chat.peer!.handle}'
              : context.l10n.directChat
        : context.l10n.room(chat.spaceName);
    return Semantics(
      checked: selected,
      child: AppRow(
        title: chat.title,
        leading: ChatAvatar(chat: chat, size: 44),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
        end: RowTick(on: selected),
        onTap: onTap,
      ),
    );
  }
}

class _MessengerRow extends StatelessWidget {
  const _MessengerRow({required this.chat, required this.selected, required this.onTap});

  final BridgedChat chat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: selected,
    child: AppRow(
      key: ValueKey('forward-to-${chat.id}'),
      title: chat.title,
      leading: NetworkMark(network: chat.platform, size: 40),
      subtitle: Text(
        networkName(chat.platform),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppRow.subtitleStyle(context),
      ),
      end: RowTick(on: selected),
      onTap: onTap,
    ),
  );
}
