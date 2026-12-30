import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tooti/src/core/live/live_connection.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/core/live/live_reader.dart';

/// Plays the node: every request is written down, and the test answers it.
class _Node {
  final requests = <_Request>[];
  int status = 200;

  /// Nothing arrives on a stream (a proxy holds it back).
  bool heldBack = false;

  Future<http.StreamedResponse> open(String path, Map<String, dynamic> body, {required Future<void> abort}) async {
    final r = _Request(path.split('/').last, body);
    requests.add(r);
    unawaited(
      abort.then((_) {
        if (!r.out.isClosed) {
          r.aborted = true;
          r.out
            ..addError(http.RequestAbortedException())
            ..close();
        }
      }),
    );
    if (r.path == 'watch') unawaited(r.out.close());
    return http.StreamedResponse(r.out.stream, status);
  }

  List<String> get paths => [for (final r in requests) r.path];
  _Request get last => requests.last;
}

class _Request {
  _Request(this.path, this.body);
  final String path;
  final Map<String, dynamic> body;
  final out = StreamController<List<int>>();
  bool aborted = false;

  void say(Map<String, dynamic> frame) => out.add(utf8.encode('data: ${jsonEncode(frame)}\n\n'));
  void answer(Map<String, dynamic> frame) {
    out
      ..add(utf8.encode(jsonEncode(frame)))
      ..close();
  }
}

const _quick = LiveTiming(
  firstEvent: Duration(milliseconds: 40),
  silence: Duration(milliseconds: 80),
  hold: Duration(milliseconds: 100),
  firstRetry: Duration(milliseconds: 2),
  longestRetry: Duration(milliseconds: 4),
  oldNode: Duration(milliseconds: 60),
);

Future<void> _soon([int ms = 10]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late _Node node;
  late LiveConnection live;
  late List<LiveEvent> heard;

  setUp(() {
    node = _Node();
    live = LiveConnection(node.open, timing: _quick);
    heard = [];
  });
  tearDown(() => live.dispose());

  void hear(Set<String> topics, {String space = '', Duration? unheard}) =>
      live.listen(LiveInterest(topics, space: space), heard.add, unheard: unheard);

  test('one open answer brings every change', () async {
    hear({'room'}, space: 's1');
    live.start();
    await _soon();
    expect(node.paths, ['stream']);
    expect(node.last.body, {'cursor': '', 'rooms': <String>[]});

    node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
    await _soon();
    expect(live.mode.value, LiveMode.streaming);
    expect(heard.single.isEverything, isTrue);

    node.last.out.add(utf8.encode(': still here\n\n'));
    node.last.say({
      'cursor': 'e:4',
      'events': [
        {'topic': 'room', 'space': 's1', 'room': 'r1'},
        {'topic': 'room', 'space': 's2', 'room': 'r9'},
        {'topic': 'something-new'},
      ],
    });
    await _soon();
    expect([for (final e in heard.skip(1)) e.room], ['r1']);
    expect(node.requests, hasLength(1), reason: 'a change costs no request here');
  });

  test('a dropped line goes on where it stopped', () async {
    live.start();
    await _soon();
    node.last.say({'stream': 'x', 'cursor': 'e:7', 'reset': true});
    await _soon();
    await node.last.out.close();
    await _soon();
    expect(node.paths, ['stream', 'stream']);
    expect(node.last.body['cursor'], 'e:7');
  });

  test('a line that fell silent is given up', () async {
    live.start();
    await _soon();
    final first = node.last..say({'stream': 'x', 'cursor': 'e:7', 'reset': true});
    await _soon(130);
    expect(first.aborted, isTrue);
    expect(node.requests.length, greaterThan(1));
  });

  test('where a proxy holds streams back, one waiting request takes over', () async {
    hear({'direct'});
    live.start();
    await _soon(60);
    expect(node.paths, ['stream', 'poll']);
    node.last.answer({'cursor': 'e:1', 'reset': true});
    await _soon();
    expect(live.mode.value, LiveMode.asking);
    expect(node.last.body, {'cursor': 'e:1', 'rooms': <String>[], 'wait_ms': 100});
    node.last.answer({
      'cursor': 'e:2',
      'events': [
        {'topic': 'direct'},
      ],
    });
    await _soon();
    expect(heard, hasLength(2));

    // Opening a room does not wait for the request that is waiting.
    final waiting = node.last;
    live.watch('r1');
    await _soon();
    expect(waiting.aborted, isTrue);
    expect(node.last.body['rooms'], ['r1']);
  });

  test('with an older node things are read at their own pace, and it is tried again', () async {
    node.status = 404;
    hear({'direct'}, unheard: const Duration(milliseconds: 15));
    live.start();
    await _soon(50);
    expect(live.mode.value, LiveMode.unheard);
    expect(node.requests, hasLength(1));
    expect(heard.length, greaterThanOrEqualTo(2));

    node.status = 200;
    await _soon(40);
    expect(node.requests, hasLength(2));
    node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
    await _soon();
    expect(live.mode.value, LiveMode.streaming);
    final count = heard.length;
    await _soon(40);
    expect(heard, hasLength(count), reason: 'no more reading at a pace');
  });

  test('a node that cannot be reached does not leave the app deaf', () async {
    node.status = 502;
    hear({'direct'}, unheard: const Duration(milliseconds: 10));
    live.start();
    await _soon(60);
    expect(live.mode.value, LiveMode.unheard);
    expect(node.requests.length, greaterThan(4));
    expect(heard, isNotEmpty);
  });

  test('nothing is asked in the background or signed out', () async {
    live.start();
    await _soon();
    final first = node.last..say({'stream': 'x', 'cursor': 'e:3', 'reset': true});
    await _soon();
    live.pause();
    await _soon();
    expect(first.aborted, isTrue);
    expect(live.mode.value, LiveMode.off);
    expect(node.requests, hasLength(1));
    live.resume();
    await _soon();
    expect(node.last.body['cursor'], 'e:3');

    live.stop();
    await _soon(30);
    expect(node.requests, hasLength(2));
    live.start();
    await _soon();
    expect(node.last.body['cursor'], '', reason: 'another person starts anew');
  });

  test('the rooms on screen are told once per change of screen', () async {
    final leave = live.watch('r1');
    live.start();
    await _soon();
    expect(node.last.body['rooms'], ['r1']);
    node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
    await _soon();
    leave();
    leave();
    live.watch('r2');
    live.watch('r2');
    await _soon();
    expect(node.paths, ['stream', 'watch']);
    expect(node.last.body, {
      'stream': 'x',
      'rooms': ['r2'],
    });
  });

  test('an answer being written is put together from its parts', () async {
    hear({'activity', 'room'});
    live.start();
    await _soon();
    void write(Map<String, dynamic> writer) => node.last.say({
      'cursor': 'e:2',
      'events': [
        {
          'topic': 'activity',
          'room': 'r1',
          'data': {
            'writers': [writer],
          },
        },
      ],
    });
    node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
    write({'key': 'coder', 'agent': 'coder', 'text': 'Hel'});
    write({'key': 'coder', 'agent': 'coder', 'kept': true, 'add': 'lo'});
    write({'key': 'coder', 'agent': 'coder', 'kept': true, 'detail': 'checking'});
    await _soon();
    final texts = [for (final e in heard.skip(1)) (e.data['writers'] as List<LiveWriter>).single];
    expect([for (final w in texts) w.text], ['Hel', 'Hello', 'Hello']);
    expect(texts.last.detail, 'checking');

    // The beginning is not here: the room is read again.
    write({'key': 'other', 'kept': true, 'add': '…'});
    await _soon();
    expect(heard.last.topic, 'room');
    expect(heard.last.room, 'r1');
  });

  group('a request that did not reach the node', () {
    setUp(() {
      live.dispose();
      live = LiveConnection(
        node.open,
        timing: const LiveTiming(
          firstRetry: Duration(milliseconds: 2),
          longestRetry: Duration(milliseconds: 4),
          firstAgain: Duration(milliseconds: 5),
        ),
      );
    });

    test('has everything read again a little later, once for many of them', () async {
      hear({'direct'});
      live.start();
      await _soon();
      node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
      await _soon();
      heard.clear();
      live
        ..missed()
        ..missed();
      expect(heard, isEmpty);
      await _soon(20);
      expect(heard.single.isEverything, isTrue);
    });

    test('is made up for when the line is back, though nothing else was missed', () async {
      hear({'direct'});
      live.start();
      await _soon();
      node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
      await _soon();
      heard.clear();
      live.missed();
      await node.last.out.close();
      await _soon();
      live.missed();
      expect(heard, isEmpty);
      node.last.say({'stream': 'y', 'cursor': 'e:1'});
      await _soon();
      expect(heard, hasLength(1));
    });

    test('that never gets through is not made up for forever', () async {
      live.start();
      await _soon();
      node.last.say({'stream': 'x', 'cursor': 'e:1', 'reset': true});
      await _soon();
      live.listen(const LiveInterest({'direct'}), (e) {
        heard.add(e);
        live.missed();
      });
      live.missed();
      await _soon(400);
      expect(heard, hasLength(5));
    });

    test('is nothing to someone who signed out', () async {
      hear({'direct'});
      live
        ..start()
        ..missed()
        ..stop()
        ..missed();
      await _soon(20);
      expect(heard, isEmpty);
    });
  });

  test('what carries the change itself is not told that something was missed', () {
    final still = LiveConnection.still();
    still.hear(const LiveInterest({'direct_typing'}), heard.add);
    still
      ..deliver(LiveEvent.everything)
      ..deliver(const LiveEvent('direct_typing', id: 'ada'));
    expect(heard.single.id, 'ada');
  });

  test('a reader reads once for many changes, and once more for the ones meanwhile', () async {
    final still = LiveConnection.still();
    var reads = 0;
    var gate = Completer<void>();
    final reader = LiveReader(
      still,
      const LiveInterest({'direct'}),
      () {
        reads++;
        return gate.future;
      },
      unheard: const Duration(seconds: 1),
      rest: Duration.zero,
    );
    for (var i = 0; i < 5; i++) {
      still.deliver(const LiveEvent('direct'));
    }
    still.deliver(const LiveEvent('wallet'));
    expect(reads, 1);
    final first = gate;
    gate = Completer<void>()..complete();
    first.complete();
    await _soon();
    expect(reads, 2);
    reader.close();
    still.deliver(LiveEvent.everything);
    expect(reads, 2);
  });
}
