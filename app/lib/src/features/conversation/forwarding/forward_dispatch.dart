import 'package:flutter/foundation.dart';

import '../../../core/brand/brand.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/local_messenger/room_sync.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/services/tooti_service.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_message.dart';
import '../../../domain/models/room_message.dart';
import '../../../shared/widgets/network_mark.dart';
import '../presentation/room_chat_actions.dart';

/// Somewhere a message can go: a Decillion chat or room, or a chat of a connected messenger.
@immutable
class ForwardTarget {
  const ForwardTarget.room(ChatSummary this.room) : messenger = null;
  const ForwardTarget.messenger(BridgedChat this.messenger) : room = null;

  final ChatSummary? room;
  final BridgedChat? messenger;

  String get key => room != null ? 'r:${room!.key}' : 'm:${messenger!.id}';
  String get title => room?.title ?? messenger!.title;
  bool get isMessenger => messenger != null;

  @override
  bool operator ==(Object other) => other is ForwardTarget && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// What the person asked for: these messages, to these places, with these options.
class ForwardRequest {
  const ForwardRequest({
    required this.messages,
    required this.targets,
    this.names = const {},
    this.origin,
    this.note = '',
    this.hideSender = false,
  });

  /// The messages, oldest first, as the Decillion chat screen reads them.
  final List<RoomMessage> messages;
  final List<ForwardTarget> targets;

  /// Who wrote each message, by message id.
  final Map<String, String> names;
  final ForwardOrigin? origin;
  final String note;
  final bool hideSender;
}

/// What became of a forward: how many places got it, and which did not (with why).
class ForwardReport {
  ForwardReport();
  int done = 0;
  int skipped = 0;
  final failed = <({ForwardTarget target, String error})>[];
  int get total => done + failed.length;
}

/// The "who it is from" line of a copy: the sender's name when all the messages are one person's, and where they were said.
String forwardOrigin(ForwardRequest r) {
  final who = {
    for (final m in r.messages)
      if ((r.names[m.id] ?? m.senderName).trim().isNotEmpty) (r.names[m.id] ?? m.senderName).trim(),
  };
  final place = r.origin == null ? '' : networkName(r.origin!.chat.platform);
  final name = who.length == 1 ? who.single : '';
  return [name, place].where((p) => p.isNotEmpty).join(' · ');
}

/// The words of a bundle of messages as one text: each on its own paragraph, led by its sender's name when several people wrote them.
String forwardText(ForwardRequest r) {
  final names = {for (final m in r.messages) r.names[m.id] ?? m.senderName};
  final many = names.length > 1;
  final parts = <String>[];
  for (final m in r.messages) {
    final text = _wordsOf(r, m).trim();
    if (text.isEmpty) continue;
    final who = (r.names[m.id] ?? m.senderName).trim();
    parts.add(many && who.isNotEmpty ? '$who: $text' : text);
  }
  return parts.join('\n\n');
}

/// What a message says when it is only words: its text, a place as its label and a link, a contact as its name and number.
String _wordsOf(ForwardRequest r, RoomMessage m) {
  final b = _bridged(r, m.id);
  if (b == null) return m.body;
  final parts = <String>[
    if (m.body.trim().isNotEmpty) m.body.trim(),
    if (b.location.isNotEmpty) '📍 ${_geoLink(b.location)}',
    if (b.contact != null) '👤 ${b.contact!.name} ${b.contact!.phone}'.trim(),
  ];
  return parts.join('\n');
}

String _geoLink(String geo) {
  final c = geo.replaceFirst('geo:', '').split(',');
  if (c.length < 2) return geo;
  return 'https://www.openstreetmap.org/?mlat=${c[0]}&mlon=${c[1].split(';').first}#map=17/${c[0]}/${c[1].split(';').first}';
}

BridgedMessage? _bridged(ForwardRequest r, String id) {
  for (final b in r.origin?.messages ?? const <BridgedMessage>[]) {
    if (b.id == id) return b;
  }
  return null;
}

/// Sends [r]. A messenger chat of the same network, a messenger of another network and a Decillion chat are each given the
/// messages the way they take them; one place failing never stops the others.
Future<ForwardReport> runForward(
  ForwardRequest r, {
  required TootiService service,
  required MessengerRepository? messengers,
  RoomChatActions? actions,
}) async {
  final report = ForwardReport();
  final toMessengers = [for (final t in r.targets) if (t.isMessenger) t];
  final toRooms = [for (final t in r.targets) if (!t.isMessenger) t];

  if (toMessengers.isNotEmpty) {
    final repo = messengers;
    if (repo == null) {
      for (final t in toMessengers) {
        report.failed.add((target: t, error: ''));
      }
    } else if (r.origin != null && !isLocalChat(r.origin!.chat.id) && toMessengers.every((t) => !isLocalChat(t.messenger!.id))) {
      // The node does it: it forwards natively inside one account and copies everywhere else, files included.
      try {
        final results = await repo.forwardMany(
          r.origin!.chat.id,
          [for (final m in r.origin!.messages) m.id],
          [for (final t in toMessengers) t.messenger!.id],
          hideAuthor: r.hideSender,
          comment: r.note,
        );
        final byTarget = {for (final x in results) x.to: x};
        for (final t in toMessengers) {
          final x = byTarget[t.messenger!.id];
          if (x != null && x.ok) {
            report.done++;
            report.skipped += x.skipped;
          } else {
            report.failed.add((target: t, error: x?.error ?? ''));
          }
        }
      } catch (e) {
        for (final t in toMessengers) {
          report.failed.add((target: t, error: errorText(e)));
        }
      }
    } else {
      // Words (and a Decillion chat's files) written into each chat from here: the source is a Decillion chat or a chat that runs
      // on this device, so the node has nothing to forward from.
      for (final t in toMessengers) {
        try {
          await _copyInto(repo, t.messenger!, r, actions);
          report.done++;
        } catch (e) {
          report.failed.add((target: t, error: errorText(e)));
        }
      }
    }
  }

  if (toRooms.isNotEmpty) {
    List<String> files;
    try {
      files = await _decillionFiles(r, messengers, actions);
    } catch (_) {
      files = const [];
    }
    final body = forwardedBundleBody(r);
    for (final t in toRooms) {
      final c = t.room!;
      try {
        if (c.direct) {
          await service.sendDirectMessage(c.peer?.id ?? c.roomId, body, attachments: files);
        } else {
          await service.sendRoomMessage(c.spaceId, c.roomId, body, attachments: files);
        }
        report.done++;
      } catch (e) {
        report.failed.add((target: t, error: errorText(e)));
      }
    }
  }
  return report;
}

/// The files of the messages as Decillion files: a Decillion chat's already are; a messenger's are kept first.
Future<List<String>> _decillionFiles(ForwardRequest r, MessengerRepository? repo, RoomChatActions? actions) async {
  final out = <String>[];
  final origin = r.origin;
  if (origin == null) {
    for (final m in r.messages) {
      for (final f in m.attachments) {
        if (f.id.isNotEmpty) out.add(f.id);
      }
    }
    return out;
  }
  if (repo == null) return out;
  for (final b in origin.messages) {
    final url = b.media?.url ?? '';
    if (url.isEmpty || b.redacted) continue;
    try {
      final id = await repo.keepMedia(url, chat: origin.chat.id);
      if (id.isNotEmpty) out.add(id);
    } catch (_) {
      // A file that cannot be kept stays behind; the words still go.
    }
  }
  return out;
}

/// The text a Decillion chat gets: the person's note, the "Forwarded from" line, then the words.
@visibleForTesting
String forwardedBundleBody(ForwardRequest r) {
  final text = forwardText(r);
  final note = r.note.trim();
  final head = r.hideSender
      ? ''
      : (() {
          final from = forwardOrigin(r);
          if (from.isEmpty) return appL10n.forwardedMessage;
          return appL10n.forwardedFrom(_escapeMd(from));
        })();
  return [note, head, text].where((p) => p.trim().isNotEmpty).join('\n\n');
}

String _escapeMd(String text) => text.replaceAll(r'\', r'\\').replaceAll('*', r'\*').replaceAll('_', r'\_');

/// Writes the messages into one messenger chat from here: words as words, a Decillion chat's files as files.
Future<void> _copyInto(MessengerRepository repo, BridgedChat to, ForwardRequest r, RoomChatActions? actions) async {
  final from = forwardOrigin(r);
  final head = r.hideSender ? '' : '↪ ${appL10n.forwardedFrom2}${from.isEmpty ? Brand.name : from}';
  if (r.note.trim().isNotEmpty) await repo.send(to.id, r.note.trim());
  var first = true;
  for (final m in r.messages) {
    final text = _wordsOf(r, m).trim();
    final lead = first ? head : '';
    first = false;
    final files = m.attachments;
    if (files.isEmpty) {
      final words = [lead, text].where((p) => p.isNotEmpty).join('\n\n');
      if (words.isNotEmpty) await repo.send(to.id, words);
      continue;
    }
    var caption = [lead, text].where((p) => p.isNotEmpty).join('\n\n');
    for (final f in files) {
      final bytes = f.bytes ?? await actions?.mediaBytes(f);
      if (bytes == null || bytes.isEmpty) continue;
      await repo.sendMedia(to.id, bytes, name: f.name, mime: f.mime, caption: caption, voice: f.voice, durationMs: f.durationMs);
      caption = '';
    }
  }
}
