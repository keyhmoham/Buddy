import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/my_places.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_empty.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/sheet_body.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../shared/widgets/chat_avatar.dart';

/// Opens a picker of the caller's chats and project rooms to forward
/// [message] into. Returns how many destinations received it.
Future<int?> showForwardMessageSheet(
  BuildContext context, {
  required RoomMessage message,
  String fromName = '',
  String excludeSpaceId = '',
  String excludeRoomId = '',
}) => showAdaptivePanel<int>(
  context,
  ForwardMessageSheet(
    message: message,
    fromName: fromName,
    excludeSpaceId: excludeSpaceId,
    excludeRoomId: excludeRoomId,
  ),
  breakpoint: 720,
  maxWidth: 520,
  maxHeight: 720,
  heightFactor: .88,
);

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
    required this.message,
    this.fromName = '',
    this.excludeSpaceId = '',
    this.excludeRoomId = '',
  });
  final RoomMessage message;
  final String fromName;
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

  RoomMessage get message => widget.message;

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

  List<ChatSummary> get _chats => _open(ref.watch(directChatsProvider).value);

  String get _q => _query.text.trim().toLowerCase();

  List<ChatSummary> get _visible => _chats
      .where((c) => _q.isEmpty || '${c.title} ${c.spaceName} ${c.peer?.handle ?? ''}'.toLowerCase().contains(_q))
      .toList();

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    setState(() => _sending = true);
    final service = ref.read(buddyServiceProvider);
    final body = forwardedMessageBody(message, fromName: widget.fromName, note: _note.text);
    final attachments = [
      for (final f in message.attachments)
        if (f.id.isNotEmpty) f.id,
    ];
    final targets = _open(ref.read(directChatsProvider).value).where((c) => _selected.contains(c.key)).toList();
    final results = await Future.wait([
      for (final c in targets)
        () async {
          try {
            if (c.direct) {
              await service.sendDirectMessage(c.peer?.id ?? c.roomId, body, attachments: attachments);
            } else {
              await service.sendRoomMessage(c.spaceId, c.roomId, body, attachments: attachments);
            }
            return true;
          } catch (_) {
            return false;
          }
        }(),
    ]);
    if (!mounted) return;
    final done = results.where((ok) => ok).length;
    final failed = results.length - done;
    final messenger = context.messenger;
    if (failed == 0) {
      Navigator.pop(context, done);
      messenger(done == 1 ? context.l10n.forwarded : context.l10n.forwardedToChats(done));
    } else {
      setState(() => _sending = false);
      messenger(done == 0 ? context.l10n.couldNotForwardTheMessage : context.l10n.forwardedToFailed(done, failed));
    }
  }

  @override
  Widget build(BuildContext context) {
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
                fromName: widget.fromName,
                headers: ref.watch(buddyServiceProvider).authHeaders(),
                resolveUrl: ref.watch(buddyServiceProvider).resolveContentUrl,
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
          ],
        ),
        body: read.isLoading && !read.hasValue
            ? Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: const Column(children: [SkeletonListTile(), SkeletonListTile(), SkeletonListTile()]),
              )
            : read.hasError && !read.hasValue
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
                        final c = chats[i];
                        return _ChatRow(
                          chat: c,
                          selected: _selected.contains(c.key),
                          userId: ref.read(sessionProvider).session?.accountId ?? '',
                          onTap: () => setState(() {
                            if (!_selected.remove(c.key)) _selected.add(c.key);
                          }),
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
    padding: context.insets(const EdgeInsets.fromLTRB(16, 10, 16, 14)),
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
  const _Preview({required this.message, required this.fromName, required this.headers, this.resolveUrl});

  final RoomMessage message;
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
              if (files > 0)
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
