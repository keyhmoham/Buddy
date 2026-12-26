import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../shared/widgets/chat_avatar.dart';
import '../../../../design/theme/shapes.dart';

/// Opens a picker of the caller's chats and project rooms to forward
/// [message] into. Returns how many destinations received it.
Future<int?> showForwardMessageSheet(
  BuildContext context, {
  required AppDependencies dependencies,
  required RoomMessage message,
  String fromName = '',
  String excludeSpaceId = '',
  String excludeRoomId = '',
}) =>
    showAdaptivePanel<int>(
      context,
      ForwardMessageSheet(
        dependencies: dependencies,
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
String forwardedMessageBody(
  RoomMessage message, {
  String fromName = '',
  String note = '',
}) {
  final who = fromName.trim();
  final attribution = who.isEmpty
      ? appL10n.forwardedMessage
      : appL10n.forwardedFrom(_escapeMd(who));
  final original = message.body.trim();
  final core = original.isEmpty ? attribution : '$attribution\n\n$original';
  final n = note.trim();
  return n.isEmpty ? core : '$n\n\n$core';
}

String _escapeMd(String text) =>
    text.replaceAll(r'\', r'\\').replaceAll('*', r'\*').replaceAll('_', r'\_');

class ForwardMessageSheet extends StatefulWidget {
  const ForwardMessageSheet({
    super.key,
    required this.dependencies,
    required this.message,
    this.fromName = '',
    this.excludeSpaceId = '',
    this.excludeRoomId = '',
  });

  final AppDependencies dependencies;
  final RoomMessage message;
  final String fromName;
  final String excludeSpaceId;
  final String excludeRoomId;

  @override
  State<ForwardMessageSheet> createState() => _ForwardMessageSheetState();
}

class _ForwardMessageSheetState extends State<ForwardMessageSheet> {
  List<ChatSummary> _chats = const [];
  bool _loading = true;
  String? _loadError;
  final _selected = <String>{};
  final _query = TextEditingController();
  final _note = TextEditingController();
  bool _sending = false;

  RoomMessage get message => widget.message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final chats = await widget.dependencies.service.fetchChats();
      if (!mounted) return;
      setState(() {
        _chats = [
          for (final c in chats)
            if (c.canSend &&
                !(c.spaceId == widget.excludeSpaceId &&
                    c.roomId == widget.excludeRoomId))
              c
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$e';
      });
    }
  }

  String get _q => _query.text.trim().toLowerCase();

  List<ChatSummary> get _visible => _chats
      .where((c) =>
          _q.isEmpty ||
          '${c.title} ${c.spaceName} ${c.peer?.handle ?? ''}'
              .toLowerCase()
              .contains(_q))
      .toList();

  Future<void> _send() async {
    if (_selected.isEmpty || _sending) return;
    setState(() => _sending = true);
    final service = widget.dependencies.service;
    final body = forwardedMessageBody(message,
        fromName: widget.fromName, note: _note.text);
    final attachments = [
      for (final f in message.attachments)
        if (f.id.isNotEmpty) f.id
    ];
    final targets = _chats.where((c) => _selected.contains(c.key)).toList();
    final results = await Future.wait([
      for (final c in targets)
        () async {
          try {
            if (c.direct) {
              await service.sendDirectMessage(
                c.peer?.id ?? c.roomId,
                body,
                attachments: attachments,
              );
            } else {
              await service.sendRoomMessage(c.spaceId, c.roomId, body,
                  attachments: attachments);
            }
            return true;
          } catch (_) {
            return false;
          }
        }()
    ]);
    if (!mounted) return;
    final done = results.where((ok) => ok).length;
    final failed = results.length - done;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (failed == 0) {
      Navigator.pop(context, done);
      messenger?.showSnackBar(SnackBar(
          content: Text(done == 1
              ? context.l10n.forwarded
              : context.l10n.forwardedToChats(done))));
    } else {
      setState(() => _sending = false);
      messenger?.showSnackBar(SnackBar(
          content: Text(done == 0
              ? context.l10n.couldNotForwardTheMessage
              : context.l10n.forwardedToFailed(done, failed))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chats = _visible;
    // The adaptive panel hosting this body paints the surface.
    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 18, 12, 8)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.forwardTo,
                          style: TextStyle(
                              fontSize: context.text.heading, fontWeight: context.weight(700))),
                      SizedBox(height: context.space(2)),
                      Text(
                        context.l10n.directChatsAndProjectRoomsYou,
                        style: TextStyle(
                            fontSize: context.text.label, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(AppIcons.close)),
              ],
            ),
          ),
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 10)),
            child: _Preview(
              message: message,
              fromName: widget.fromName,
              headers: widget.dependencies.service.authHeaders(),
              resolveUrl: widget.dependencies.service.resolveContentUrl,
            ),
          ),
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 8)),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: Icon(AppIcons.search, size: context.iconSize(20)),
                hintText: context.l10n.searchChats,
                filled: true,
                fillColor: context.surfaceColor(SurfaceRole.inset),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? Padding(
                    padding: context.insets(const EdgeInsets.all(16)),
                    child: const Column(children: [
                      SkeletonListTile(),
                      SkeletonListTile(),
                      SkeletonListTile(),
                    ]),
                  )
                : _loadError != null && _chats.isEmpty
                    ? Center(
                        child: Padding(
                          padding: context.insets(const EdgeInsets.all(24)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(AppIcons.cloudOff,
                                  size: context.iconSize(36), color: scheme.onSurfaceVariant),
                              SizedBox(height: context.space(10)),
                              Text(context.l10n.chatsCouldNotBeLoaded,
                                  style:
                                      TextStyle(fontWeight: context.weight(700))),
                              SizedBox(height: context.space(8)),
                              TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _loading = true;
                                      _loadError = null;
                                    });
                                    _load();
                                  },
                                  child: Text(context.l10n.tryAgain)),
                            ],
                          ),
                        ),
                      )
                    : chats.isEmpty
                        ? Center(
                            child: Padding(
                              padding: context.insets(const EdgeInsets.all(28)),
                              child: Text(
                                _q.isEmpty
                                    ? context.l10n.noOtherChatsToForwardTo
                                    : context.l10n.noChatMatches(_query.text.trim()),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: context.text.body,
                                    color: scheme.onSurfaceVariant),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 12)),
                            itemCount: chats.length,
                            itemBuilder: (context, i) {
                              final c = chats[i];
                              final on = _selected.contains(c.key);
                              return _ChatRow(
                                chat: c,
                                selected: on,
                                userId: widget.dependencies.sessionController
                                        .session?.accountId ??
                                    '',
                                onTap: () => setState(() {
                                  if (!_selected.remove(c.key)) {
                                    _selected.add(c.key);
                                  }
                                }),
                              );
                            },
                          ),
          ),
          _bottomBar(scheme),
        ],
      ),
    );
  }

  Widget _bottomBar(ColorScheme scheme) => Container(
        padding: context.insets(const EdgeInsets.fromLTRB(16, 10, 16, 14)),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: .5)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selected.isNotEmpty) ...[
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(AppIcons.chat),
                  hintText: context.l10n.addAMessageOptional,
                ),
              ),
              SizedBox(height: context.space(10)),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    _selected.isEmpty
                        ? context.l10n.pickOneOrMoreChats
                        : '${_selected.length} selected',
                    style: TextStyle(
                        fontSize: context.text.label, color: scheme.onSurfaceVariant),
                  ),
                ),
                FilledButton.icon(
                  onPressed:
                      _selected.isEmpty || _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(AppIcons.forwardTo, size: context.iconSize(18)),
                  label: Text(_sending ? context.l10n.sending : context.l10n.forward),
                ),
              ],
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
  });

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
                child: Text(context.l10n.from(who),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                        color: scheme.primary)),
              ),
              if (files > 0)
                Text(
                  files == 1 ? context.l10n.n1File : '$files files',
                  style: TextStyle(
                      fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
            ],
          ),
          if (body.isNotEmpty) ...[
            SizedBox(height: context.space(6)),
            DefaultTextStyle.merge(
              style: TextStyle(
                  fontSize: context.text.label, height: 1.35, color: scheme.onSurface),
              child: RichPostContent(body,
                  headers: headers, resolveUrl: resolveUrl),
            ),
          ] else if (files > 0)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 6)),
              child: Text(context.l10n.attachment,
                  style: TextStyle(
                      fontSize: context.text.label,
                      fontStyle: FontStyle.italic,
                      color: scheme.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.chat,
    required this.selected,
    required this.onTap,
    this.userId = '',
  });

  final ChatSummary chat;
  final bool selected;
  final VoidCallback onTap;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = chat.saved
        ? context.l10n.yourAssistant
        : chat.direct
            ? (chat.peer?.isAgent ?? false)
                ? context.l10n.agent
                : (chat.peer?.handle.isNotEmpty ?? false)
                    ? '@${chat.peer!.handle}'
                    : context.l10n.directChat
            : context.l10n.room(chat.spaceName);
    return Material(
      color: selected
          ? ThemeRoles.selectedFill(context)
          : Colors.transparent,
      shape: context.style.shapeOf(context.corners(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 7)),
          child: Row(
            children: [
              ChatAvatar(
                chat: chat,
                radius: 20,
              ),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(chat.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: context.weight(700))),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: context.text.small, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: context.motion(160),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? scheme.primary : Colors.transparent,
                  border: Border.all(
                    width: 2,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                ),
                child: selected
                    ? Icon(AppIcons.check,
                        size: context.iconSize(14), color: scheme.onPrimary)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
