import '../../../../core/l10n/l10n.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_message.dart';

String clock(DateTime t) => appDigits(_clockText(t));

String _clockText(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// A short line standing for a message (a reply quote, a chat list line, a draft banner).
String previewOf(BridgedMessage m) {
  if (m.redacted) return appL10n.deletedMessage;
  if (m.poll != null) return '📊 ${m.poll!.question}';
  final body = m.body.trim().replaceAll(RegExp(r'\s+'), ' ');
  switch (m.kind) {
    case 'image':
      return body.isEmpty || body == m.media?.name ? appL10n.photo2 : '📷 $body';
    case 'video':
      return body.isEmpty || body == m.media?.name ? appL10n.video3 : '🎬 $body';
    case 'audio':
      return (m.media?.voice ?? false)
          ? appL10n.voiceMessage
          : '🎵 ${m.media?.name.isNotEmpty == true ? m.media!.name : 'Audio'}';
    case 'file':
      return '📎 ${m.media?.name.isNotEmpty == true ? m.media!.name : 'File'}';
    case 'sticker':
      return appL10n.sticker;
    case 'location':
      return appL10n.location2;
    case 'contact':
      return m.contact == null ? body : '👤 ${m.contact!.name}';
  }
  return body;
}

/// Whether [m] may still be edited, by what the bridge says about its edit window.
bool canEditNow(BridgedMessage m, BridgedCaps caps, {DateTime? now}) {
  if (!m.sender.me || !caps.edit || m.redacted || m.kind != 'text' || m.poll != null) return false;
  if (caps.editMaxAgeSeconds > 0) {
    final age = (now ?? DateTime.now()).difference(m.at).inSeconds;
    if (age > caps.editMaxAgeSeconds) return false;
  }
  return true;
}

/// Whether [m] may still be deleted for everyone.
bool canDeleteNow(BridgedMessage m, BridgedCaps caps, {DateTime? now}) {
  if (!m.sender.me || !caps.delete || m.redacted) return false;
  if (caps.deleteMaxAgeSeconds > 0) {
    final age = (now ?? DateTime.now()).difference(m.at).inSeconds;
    if (age > caps.deleteMaxAgeSeconds) return false;
  }
  return true;
}
