import 'package:buddy/src/domain/models/messenger.dart';
import 'package:buddy/src/domain/models/messenger_message.dart';
import 'package:buddy/src/domain/models/reaction_choices.dart';
import 'package:buddy/src/features/messengers/presentation/chat/message_rules.dart';
import 'package:flutter_test/flutter_test.dart';

BridgedMessage m(
  String id,
  int ts, {
  String from = 'a',
  bool me = false,
  String kind = 'text',
  String body = 'hi',
  String reply = '',
  BridgedMedia? media,
  BridgedPoll? poll,
  bool redacted = false,
}) => BridgedMessage(
  id: id,
  chatId: 'c',
  sender: BridgedSender(id: from, name: from, me: me),
  kind: kind,
  body: body,
  ts: ts,
  replyTo: reply,
  media: media,
  poll: poll,
  redacted: redacted,
);

final t0 = DateTime(2026, 5, 10, 10).millisecondsSinceEpoch;
int min(int n) => t0 + n * 60 * 1000;

void main() {
  test('previewOf names what a message without text is', () {
    expect(
      previewOf(
        m(
          '1',
          1,
          kind: 'image',
          body: 'p.jpg',
          media: const BridgedMedia(url: 'u', name: 'p.jpg'),
        ),
      ),
      '📷 Photo',
    );
    expect(
      previewOf(
        m(
          '1',
          1,
          kind: 'audio',
          body: '',
          media: const BridgedMedia(url: 'u', voice: true),
        ),
      ),
      '🎤 Voice message',
    );
    expect(
      previewOf(
        m(
          '1',
          1,
          kind: 'text',
          body: 'Q?',
          poll: const BridgedPoll(question: 'Lunch?', answers: []),
        ),
      ),
      '📊 Lunch?',
    );
    expect(previewOf(m('1', 1, redacted: true)), 'Deleted message');
    expect(previewOf(m('1', 1, body: 'a\n\n  b')), 'a b');
  });

  group('windows', () {
    const caps = BridgedCaps(edit: true, delete: true, editMaxAgeSeconds: 900, deleteMaxAgeSeconds: 3600);
    final sent = BridgedMessage(
      id: '1',
      chatId: 'c',
      sender: const BridgedSender(id: 'me', name: 'me', me: true),
      kind: 'text',
      body: 'x',
      ts: DateTime(2026, 5, 10, 10).millisecondsSinceEpoch,
    );
    test('WhatsApp-style 15 minute edit window and one hour delete window', () {
      expect(canEditNow(sent, caps, now: DateTime(2026, 5, 10, 10, 14)), isTrue);
      expect(canEditNow(sent, caps, now: DateTime(2026, 5, 10, 10, 16)), isFalse);
      expect(canDeleteNow(sent, caps, now: DateTime(2026, 5, 10, 10, 59)), isTrue);
      expect(canDeleteNow(sent, caps, now: DateTime(2026, 5, 10, 11, 1)), isFalse);
    });
    test('no limit when the bridge states none; never for others\' messages or when unsupported', () {
      const open = BridgedCaps(edit: true, delete: true);
      expect(canEditNow(sent, open, now: DateTime(2030)), isTrue);
      expect(canEditNow(sent, const BridgedCaps(), now: DateTime(2026)), isFalse);
      const theirs = BridgedMessage(
        id: '2',
        chatId: 'c',
        sender: BridgedSender(id: 'x', name: 'x'),
        kind: 'text',
        body: 'x',
        ts: 1,
      );
      expect(canEditNow(theirs, open), isFalse);
      expect(canDeleteNow(theirs, open), isFalse);
    });
  });

  test('quick reactions follow what the bridge allows', () {
    expect(ReactionChoices.fromCaps(const BridgedCaps()).quick, ['👍', '❤️', '😂', '😮', '😢', '🙏']);
    expect(ReactionChoices.fromCaps(const BridgedCaps(allowedReactions: ['👍', '❤️', '😂'])).quick, ['👍', '❤️', '😂']);
    expect(ReactionChoices.fromCaps(const BridgedCaps(allowedReactions: ['🔥', '✅'])).quick, ['🔥', '✅']);
  });
}
