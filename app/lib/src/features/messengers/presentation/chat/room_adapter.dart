import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../core/utils/format_bytes.dart';
import '../../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../../../data/messenger_plugins/plugin_contract.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/customization/props/text_props.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/theme/telegram_chat_style.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../domain/models/reaction_choices.dart';
import '../../../../domain/models/receipt.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../shared/widgets/chat_avatar.dart';
import '../../../conversation/presentation/room_chat_actions.dart';
import '../../../conversation/presentation/widgets/body_framing.dart';
import '../plugins/chat_kit.dart';
import '../profile/profile_words.dart';
import '../row_avatar.dart';
import 'bot_widgets.dart';
import 'media_view.dart';
import 'message_ops.dart';
import 'message_rules.dart';
import 'message_text.dart';
import 'place_bubble.dart';

/// The account id [RoomChat] is told is the signed-in person: every message the network says is
/// the person's own is given this sender.
const bridgedMe = 'me';

/// A network's message as the Decillion chat screen reads it. The screen draws its bubble, name,
/// time, quote, reactions and menu; what the network adds (a file, a poll, a plugin's card) is
/// drawn from the original by [bridgedBody].
RoomMessage roomMessageOf(BridgedMessage m) {
  final mine = m.sender.me;
  final at = DateTime.fromMillisecondsSinceEpoch(m.ts);
  return RoomMessage(
    id: m.id,
    spaceId: '',
    roomId: m.chatId,
    senderId: mine ? bridgedMe : (m.sender.id.isEmpty ? m.sender.name : m.sender.id),
    senderName: m.sender.name,
    body: m.redacted ? '' : _textOf(m),
    createdAt: at,
    replyTo: m.replyTo,
    editedAt: m.edited && !m.redacted ? at : null,
    reactions: m.redacted
        ? const []
        : [
            for (final r in m.reactions)
              for (var i = 0; i < (r.count < 1 ? 1 : r.count); i++)
                MessageReaction(userId: r.mine && i == 0 ? bridgedMe : 'other-${r.key}-$i', emoji: r.key),
          ],
    kind: m.kind == 'notice' && m.sender.id.isEmpty ? 'message' : 'message',
  );
}

String _textOf(BridgedMessage m) {
  if (m.poll != null) return '${m.poll!.question}\n${[for (final a in m.poll!.answers) '• ${a.text}'].join('\n')}';
  if (m.media != null && m.body == m.media!.name) return '';
  return m.body;
}

/// What a network's message shows inside the bubble: its file, what the network's plugin draws,
/// its text (with the network's own formatting) and its place.
Widget bridgedBody(
  BuildContext context,
  BridgedMessage m,
  Color fg, {
  required MessengerApi api,
  PluginSlots? slots,
  void Function(Uri url)? onOpenLink,
  PluginEventSink? onPluginEvent,
  void Function(BridgedButton button)? onButton,
  String pressing = '',
  BodyFraming framing = BodyFraming.none,
}) {
  final scheme = Theme.of(context).colorScheme;
  final style = Theme.of(context).textTheme.bodyMedium!.copyWith(color: fg, height: context.style(TextProps.rowLine));
  if (m.redacted) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.blocked, size: context.iconSize(14), color: fg.withValues(alpha: .6)),
        SizedBox(width: context.space(6)),
        Flexible(
          child: Text(
            context.l10n.thisMessageWasDeleted,
            style: style.copyWith(fontStyle: FontStyle.italic, color: fg.withValues(alpha: .6)),
          ),
        ),
      ],
    );
  }
  Widget node(Map<String, dynamic> n) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: 2)),
    child: PluginNodeView(
      key: ValueKey('${m.id}|${n.hashCode}'),
      node: n,
      onEvent: (h, d) => onPluginEvent?.call(h, d),
      imageUrl: (r) => api.mediaUrl(r),
    ),
  );
  final caption =
      m.contact == null &&
      (m.body.trim().isNotEmpty || m.html.trim().isNotEmpty) &&
      !(m.media != null && m.body == m.media!.name);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (m.forwarded || m.viewOnce || m.pinned)
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 3)),
          child: Wrap(
            spacing: context.space(8),
            children: [
              if (m.forwarded) _flag(context, AppIcons.forwardTo, context.l10n.forwardedLabel, fg),
              if (m.viewOnce) _flag(context, AppIcons.filter, context.l10n.viewOnceLabel, fg),
              if (m.pinned) _flag(context, AppIcons.pinFilled, context.l10n.pinnedLabel, fg),
            ],
          ),
        ),
      for (final n in slots?.above ?? const <Map<String, dynamic>>[]) node(n),
      if (m.media != null)
        Padding(
          padding: context.insets(
            EdgeInsets.only(
              bottom: framing == BodyFraming.mediaTop
                  ? 0
                  : caption || slots?.body != null
                  ? 4
                  : 0,
            ),
          ),
          child: MessageMediaView(
            message: m,
            api: api,
            foreground: fg,
            hint: slots?.media,
            radius: framing == BodyFraming.mediaOnly || framing == BodyFraming.mediaTop
                ? context.framedPictureCorner
                : null,
            fillWidth: framing == BodyFraming.mediaOnly || framing == BodyFraming.mediaTop
                ? _framedMediaWidth(context, m, framing)
                : null,
          ),
        ),
      if (slots?.body != null)
        node(slots!.body!)
      else if (caption)
        Padding(
          padding: framing != BodyFraming.mediaTop
              ? EdgeInsets.zero
              : context.insets(const EdgeInsets.fromLTRB(8, 6, 8, 0)),
          child: AutoDirection(
            text: m.body,
            child: m.kind == 'emote'
                ? Text('* ${m.sender.name} ${m.body}', style: style.copyWith(fontStyle: FontStyle.italic))
                : NetworkMessageText(
                    body: m.body,
                    html: m.html,
                    style: style,
                    linkColor: m.sender.me ? fg : scheme.primary,
                    onOpenLink: onOpenLink,
                  ),
          ),
        ),
      if (m.location.isNotEmpty && slots?.body == null)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 2)),
          child: PlaceBubble(
            geo: m.location,
            onOpen: mapLink(m.location) == null || onOpenLink == null ? null : () => onOpenLink(mapLink(m.location)!),
          ),
        ),
      if (m.contact != null && slots?.body == null) ContactBubble(contact: m.contact!, fg: fg, mine: m.sender.me),
      for (final n in slots?.below ?? const <Map<String, dynamic>>[]) node(n),
      if (m.buttons.isNotEmpty && onButton != null) MessageButtons(rows: m.buttons, onPress: onButton, busy: pressing),
    ],
  );
}

Widget _flag(BuildContext context, IconData icon, String text, Color fg) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(icon, size: context.iconSize(12), color: fg.withValues(alpha: .7)),
    SizedBox(width: context.space(3)),
    Text(
      text,
      style: TextStyle(fontSize: context.text.small, fontStyle: FontStyle.italic, color: fg.withValues(alpha: .7)),
    ),
  ],
);

/// The Decillion chat screen's actions, answered by a connected network: what the network cannot
/// do is switched off from the chat's own capabilities, so the screen does not offer it.
class BridgedChatActions extends RoomChatActions {
  BridgedChatActions({required this.repo, required this.api, required this.chatId, this.onError, this.onThreadStarted});

  /// Told when a thread was started under a message, with the thread's chat id (the page opens it).
  final void Function(String chatId)? onThreadStarted;

  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final void Function(Object error)? onError;

  BridgedChat? get _chat => repo.chat(chatId);
  BridgedCaps get _caps => _chat?.caps ?? const BridgedCaps();
  BridgedMessage? _msg(String id) {
    // A send the network has not confirmed has no id it knows yet: nothing can be done to it.
    if (repo.isUnconfirmed(id)) return null;
    for (final m in repo.messagesOf(chatId)) {
      if (m.id == id) return m;
    }
    return null;
  }

  // Files waiting to be sent, by the id handed to the screen. They are sent with the message.
  final Map<String, UploadedFile> pending = {};
  int _n = 0;

  @override
  Future<ReactionChoices> reactionChoices() => repo.reactionChoices(chatId, _caps);

  @override
  bool get canReact => _caps.reaction;
  @override
  bool get canHide => false;
  @override
  bool get canKeep => false;
  @override
  bool get canViewEditHistory => false;
  @override
  bool get canPickFolder => false;
  @override
  bool get canDesign => false;
  @override
  bool get optimisticReactions => false;

  @override
  bool get canAttach => _caps.files;

  @override
  bool get canRecordVoice => _caps.files && (_caps.voice || _caps.audio);

  @override
  bool get storesVoice => true;

  @override
  bool canReplyTo(RoomMessage m) => _caps.reply && !repo.isUnconfirmed(m.id) && !(_msg(m.id)?.redacted ?? false);

  @override
  bool canEdit(RoomMessage m) {
    final b = _msg(m.id);
    return b != null && canEditNow(b, _caps);
  }

  @override
  bool canDelete(RoomMessage m, {required bool mine, required bool moderator}) {
    final b = _msg(m.id);
    return b != null && canDeleteNow(b, _caps);
  }

  @override
  bool canForwardMessage(RoomMessage m) {
    final b = _msg(m.id);
    return b != null &&
        !b.redacted &&
        !b.viewOnce &&
        (b.body.trim().isNotEmpty || b.media != null || b.poll != null || b.location.isNotEmpty || b.contact != null);
  }

  @override
  ForwardOrigin? forwardOrigin(List<RoomMessage> messages) {
    final chat = _chat;
    if (chat == null) return null;
    final found = [for (final m in messages) ?_msg(m.id)];
    return found.isEmpty ? null : ForwardOrigin(chat: chat, messages: found);
  }

  @override
  List<(IconData, String, String)> extraMessageActions(RoomMessage m) {
    final b = _msg(m.id);
    if (b == null || b.redacted) return const [];
    final c = _caps;
    return [
      if (c.threadStart) (AppIcons.messagesSquare, appL10n.startThread, 'thread'),
      if (c.pinMessage)
        b.pinned ? (AppIcons.pin, appL10n.unpinMessage, 'unpin') : (AppIcons.pinFilled, appL10n.pinMessage, 'pin'),
      if (c.star)
        b.starred
            ? (AppIcons.star, appL10n.unstarMessage, 'unstar')
            : (AppIcons.starFilled, appL10n.starMessage, 'star'),
    ];
  }

  @override
  Future<void> runMessageAction(BuildContext context, RoomMessage m, String key) async {
    final b = _msg(m.id);
    final chat = _chat;
    if (b == null || chat == null) return;
    try {
      switch (key) {
        case 'thread':
          final name = await askText(context, title: context.l10n.threadName, initial: _threadName(b.body));
          if (name == null) return;
          final id = await repo.startThread(chatId, b.id, name);
          if (id.isNotEmpty) onThreadStarted?.call(id);
        case 'pin' || 'unpin':
          await repo.pinMessage(chatId, b.id, on: key == 'pin');
        case 'star' || 'unstar':
          await repo.star(chatId, b.id, on: key == 'star');
      }
    } catch (e) {
      onError?.call(e);
    }
  }

  /// The words of a message as a name for its thread (Discord takes at most a hundred characters).
  static String _threadName(String body) {
    final one = body.trim().replaceAll(RegExp(r'\s+'), ' ');
    final runes = one.runes.take(100).toList();
    return String.fromCharCodes(runes);
  }

  @override
  Future<void> react(RoomMessage m, String emoji) async {
    final b = _msg(m.id);
    if (b == null || !_caps.reaction) return;
    final mine = [
      for (final r in b.reactions)
        if (r.mine) r.key,
    ];
    final same = mine.where((k) => ReactionChoices.bare(k) == ReactionChoices.bare(emoji)).firstOrNull;
    if (same != null) {
      await repo.react(chatId, b.id, same, on: false);
      return;
    }
    // A network that allows one reaction per message (WhatsApp) replaces it.
    final limit = _caps.reactionLimit;
    await repo.setReaction(
      chatId,
      b.id,
      emoji,
      remove: [
        if (limit > 0)
          for (var i = 0; i <= mine.length - limit; i++) mine[i],
      ],
    );
  }

  @override
  Future<void> hide(RoomMessage m) async => throw UnsupportedError('hide');

  @override
  Future<void> keep(RoomMessage m) async => throw UnsupportedError('keep');

  @override
  Future<UploadedFile> upload({
    required String name,
    required String mime,
    required Uint8List bytes,
    bool voice = false,
    int durationMs = 0,
    List<int> waveform = const [],
  }) async {
    final max = _caps.maxFileBytes;
    if (max > 0 && bytes.length > max) {
      throw StateError('That file is larger than this network takes (${sizeLabel(max)}).');
    }
    final f = UploadedFile(
      id: 'pending-${++_n}',
      name: name,
      mime: mime,
      size: bytes.length,
      bytes: bytes,
      voice: voice,
      durationMs: durationMs,
      waveform: waveform,
    );
    pending[f.id] = f;
    return f;
  }

  @override
  Future<void> discard(UploadedFile file) async {
    pending.remove(file.id);
  }

  @override
  Map<String, String> get mediaHeaders => const {};

  @override
  String? mediaUrl(UploadedFile file) => file.contentUrl.isEmpty ? null : file.contentUrl;

  @override
  Future<Uint8List> mediaBytes(UploadedFile file) async => file.bytes ?? Uint8List(0);

  @override
  bool canAskReaders(RoomMessage m) {
    final b = _msg(m.id);
    return b != null &&
        b.sender.me &&
        !b.redacted &&
        !repo.isUnconfirmed(m.id) &&
        !isLocalChat(chatId) &&
        _chat?.kind != 'dm' &&
        (_caps.readReceipts || _caps.seenBy);
  }

  @override
  Future<MessageReaders> readersOf(RoomMessage m) => api.messageReaders(_msg(m.id)!);

  @override
  ImageProvider<Object>? pictureOf(MessageReader reader) => _picture(reader.avatar);

  @override
  ImageProvider<Object>? avatarOf(RoomMessage m) => _picture(_msg(m.id)?.sender.avatar ?? '');

  ImageProvider<Object>? _picture(String avatar) {
    final url = avatar.isEmpty ? null : api.mediaUrl(avatar);
    return url == null ? null : cachedNetworkImage(url, cacheWidth: 160);
  }
}

/// How a network message sits in its bubble: text alone shares its last line with the time, a picture or video alone has
/// no bubble, one with words fills the bubble's top edge.
BodyFraming framingOf(BridgedMessage m, {PluginSlots? slots}) {
  if (m.redacted ||
      m.poll != null ||
      m.buttons.isNotEmpty ||
      m.location.isNotEmpty ||
      m.contact != null ||
      m.kind == 'emote' ||
      slots?.body != null) {
    return BodyFraming.none;
  }
  final media = m.media;
  final caption = (m.body.trim().isNotEmpty || m.html.trim().isNotEmpty) && !(media != null && m.body == media.name);
  if (media == null) return caption && !bodyHasMarkdownBlocks(m.body) ? BodyFraming.plain : BodyFraming.none;
  final still = media.mime.startsWith('image/') && media.mime != 'image/svg+xml' && m.kind != 'sticker' && !media.gif;
  final video = media.mime.startsWith('video/') && !media.gif && m.kind != 'sticker';
  if (!still && !video) return BodyFraming.none;
  if (slots?.media?.circle ?? false) return BodyFraming.none;
  return caption ? BodyFraming.mediaTop : BodyFraming.mediaOnly;
}

/// How wide a framed picture or video is drawn: as wide as the bubble will be. A long caption makes the bubble as wide as it
/// gets, so the picture fills it; a short one leaves the picture its usual width and the caption wraps under it.
double _framedMediaWidth(BuildContext context, BridgedMessage m, BodyFraming framing) {
  // The app's own bubble keeps a thin frame round the picture.
  final widest = TelegramChat.maxBubble(context, MediaQuery.sizeOf(context).width) - 8;
  const usual = 300.0;
  final long = framing == BodyFraming.mediaTop && m.body.trim().length > 90;
  return long ? widest : usual.clamp(0.0, widest);
}

/// The line under a chat's name: whether the person is around, or how many are
/// in the group; the network's name when it said neither.
String bridgedStatusLine(BuildContext context, BridgedChat chat, String network, [BridgedPresence? presence]) {
  if (chat.kind != 'dm' && chat.members > 0) {
    final n = localDigits(context, '${chat.members}');
    return inlineText(context, '$n members · $network', '$n عضو · $network');
  }
  final around = presenceText(context, presence);
  return around.isEmpty ? network : localDigits(context, around);
}

/// A chat's face in its own header, with the badge of its network.
Widget bridgedFace(BridgedChat chat, ChatSummary summary, double size) => WithNetwork(
  network: chat.platform,
  size: size,
  child: ChatAvatar(chat: summary, size: size),
);
