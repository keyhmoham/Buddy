import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/messenger_message.dart';
import 'package:tooti/src/features/conversation/presentation/widgets/body_framing.dart';
import 'package:tooti/src/features/messengers/presentation/chat/room_adapter.dart';

BridgedMessage message({String body = '', BridgedMedia? media, String kind = 'text'}) => BridgedMessage(
  id: r'$1',
  chatId: 'c',
  sender: const BridgedSender(id: '@a', name: 'A', me: false),
  kind: kind,
  body: body,
  ts: 1,
  media: media,
);

void main() {
  test('text alone shares its last line with the time', () {
    expect(framingOf(message(body: 'hello')), BodyFraming.plain);
    expect(framingOf(message(body: '# heading\n\n- a\n- b')), BodyFraming.none);
  });

  test('a picture or video alone has no bubble; with words it fills the top of the bubble', () {
    const photo = BridgedMedia(url: 'u', mime: 'image/jpeg', name: 'a.jpg');
    expect(framingOf(message(kind: 'image', body: 'a.jpg', media: photo)), BodyFraming.mediaOnly);
    expect(framingOf(message(kind: 'image', body: 'look at this', media: photo)), BodyFraming.mediaTop);
    expect(
      framingOf(
        message(
          kind: 'video',
          media: const BridgedMedia(url: 'u', mime: 'video/mp4'),
        ),
      ),
      BodyFraming.mediaOnly,
    );
  });

  test('stickers, GIFs, voice and files keep their own look', () {
    expect(
      framingOf(
        message(
          kind: 'sticker',
          media: const BridgedMedia(url: 'u', mime: 'image/webp'),
        ),
      ),
      BodyFraming.none,
    );
    expect(
      framingOf(
        message(
          media: const BridgedMedia(url: 'u', mime: 'video/mp4', gif: true),
        ),
      ),
      BodyFraming.none,
    );
    expect(
      framingOf(
        message(
          kind: 'audio',
          media: const BridgedMedia(url: 'u', mime: 'audio/ogg', voice: true),
        ),
      ),
      BodyFraming.none,
    );
    expect(
      framingOf(
        message(
          media: const BridgedMedia(url: 'u', mime: 'application/pdf'),
        ),
      ),
      BodyFraming.none,
    );
  });
}
