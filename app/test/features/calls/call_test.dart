import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/core/live/live_event.dart';
import 'package:tooti/src/features/calls/domain/direct_call.dart';
import 'package:tooti/src/features/calls/presentation/call.dart';
import 'package:tooti/src/features/calls/presentation/rtc_session.dart';

import '../../fake_tooti_service.dart';
import '../../support/test_app.dart';

class _Node extends FakeTootiService {
  String state = 'ringing', said = '';
  bool rings = true;
  int asked = 0;
  final since = <String>[], left = <Map<String, dynamic>>[], sent = <String>[];

  Map<String, dynamic> get _call => {
    'id': 'c',
    'state': state,
    'video': false,
    if (said.isNotEmpty) 'end_reason': said,
  };

  @override
  Future<Map<String, dynamic>> callIncoming() async {
    asked++;
    return {
      'call': rings ? _call : null,
      'caller': const {'id': 'ada', 'display_name': 'Ada'},
    };
  }

  @override
  Future<Map<String, dynamic>> callAccept(String id) async {
    state = 'active';
    return {
      'call': _call,
      'ice_servers': const [
        {'urls': 'stun:x'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> callPoll(String id, {String since = ''}) async {
    this.since.add(since);
    return {
      'call': _call,
      'signals': [
        for (final s in left)
          if ('${s['created_at']}'.compareTo(since) > 0) s,
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> callSignal(String id, {required String kind, required String payload}) async {
    sent.add(kind);
    return const {};
  }
}

class _Media implements RtcSession {
  final did = <String>[];
  @override
  void Function(String kind, String payload)? onLocalSignal;
  @override
  Future<void> startLocal() async => did.add('start');
  @override
  Future<String> createOffer() async => 'my offer';
  @override
  Future<String> acceptOffer(String sdp) async {
    did.add('offer $sdp');
    return 'my answer';
  }

  @override
  Future<void> setAnswer(String sdp) async => did.add('answer $sdp');
  @override
  Future<void> addIce(String candidateJson) async => did.add('ice $candidateJson');
  @override
  Future<void> dispose() async => did.add('gone');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _signal(int n, String kind) => {
  'id': '$n',
  'kind': kind,
  'payload': '$kind$n',
  'created_at': '2026-01-01T00:00:0${n}Z',
};

void main() {
  const changed = LiveEvent('call', id: 'c');

  testWidgets('a call rings when the node says so, and stops with the caller', (tester) async {
    final node = _Node()..rings = false, app = TestApp(node)..signIn();
    final ringing = app.container.listen(incomingCallProvider, (_, _) {});
    await tester.pump();
    expect((ringing.read(), node.asked), (null, 1));
    await tester.pump(const Duration(minutes: 5));
    expect(node.asked, 1);

    node.rings = true;
    app.live.deliver(changed);
    await tester.pump();
    expect(ringing.read()?.peerName, 'Ada');
    node.rings = false;
    app.live.deliver(changed);
    await tester.pump(const Duration(seconds: 1));
    expect(ringing.read(), isNull);
  });

  testWidgets('answering keeps the name of who calls', (tester) async {
    final app = TestApp(_Node())..signIn();
    app.container.listen(incomingCallProvider, (_, _) {});
    await tester.pump();
    final call = await app.read(incomingCallProvider.notifier).accept();
    expect((call?.peerName, call?.phase, call?.iceServers.length), ('Ada', CallPhase.active, 1));
    expect(app.read(incomingCallProvider), isNull);
  });

  Future<({_Node node, TestApp app, _Media media, OpenCall Function() call})> talk(
    WidgetTester tester, {
    required bool incoming,
  }) async {
    final node = _Node()..state = 'active', media = _Media();
    final app = TestApp(
      node,
      overrides: [
        callMediaProvider.overrideWithValue(({bool video = false, List<Map<String, dynamic>>? iceServers}) => media),
      ],
    )..signIn();
    final page = app.container.listen(
      callProvider((call: const DirectCall(id: 'c', peer: 'Ada'), incoming: incoming)),
      (_, _) {},
    );
    addTearDown(page.close);
    await tester.pump();
    return (node: node, app: app, media: media, call: page.read);
  }

  testWidgets('the one who is called answers the offer; ways to reach the device wait for it', (tester) async {
    final (:node, :app, :media, :call) = await talk(tester, incoming: true);
    expect(call().media, CallMedia.connecting);
    node.left.add(_signal(1, 'ice'));
    app.live.deliver(changed);
    await tester.pump();
    expect(media.did, ['start'], reason: 'the offer is not known yet');

    node.left.addAll([_signal(2, 'offer'), _signal(3, 'ice')]);
    app.live.deliver(changed);
    await tester.pump();
    expect(media.did, ['start', 'offer offer2', 'ice ice1', 'ice ice3']);
    expect(node.sent, ['answer']);
    expect(call().media, CallMedia.connected);

    app.live.deliver(changed);
    await tester.pump();
    expect(node.since, ['', '', '2026-01-01T00:00:01Z', '2026-01-01T00:00:03Z']);
    app.container.dispose();
  });

  testWidgets('the one who calls makes one offer, and says every 15 seconds that it is there', (tester) async {
    final (:node, :app, :media, :call) = await talk(tester, incoming: false);
    expect(node.sent, ['offer']);
    node.left.add(_signal(1, 'answer'));
    app.live.deliver(changed);
    await tester.pump();
    expect((media.did.last, call().media), ('answer answer1', CallMedia.connected));
    final before = node.since.length;
    await tester.pump(const Duration(minutes: 1));
    expect(node.since.length - before, 4);
    expect(node.sent, ['offer']);
    app.container.dispose();
  });

  testWidgets('it ends when the other side ends it', (tester) async {
    final (:node, :app, :media, :call) = await talk(tester, incoming: false);
    node
      ..state = 'ended'
      ..said = 'declined';
    app.live.deliver(changed);
    await tester.pump();
    expect((call().call.phase, call().call.endReason, call().session), (CallPhase.ended, 'declined', null));
    expect(media.did.last, 'gone');
    app.container.dispose();
  });
}
