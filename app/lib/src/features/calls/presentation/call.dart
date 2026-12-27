import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../data/services/buddy_service.dart';
import '../domain/direct_call.dart';
import 'rtc_session.dart';

part 'call.freezed.dart';

/// Whether this device can carry sound and picture. On the web a call only
/// rings and is answered.
bool get callMediaSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }.contains(defaultTargetPlatform);

/// Opens the sound and picture of a call.
typedef OpenMedia = RtcSession Function({bool video, List<Map<String, dynamic>>? iceServers});

/// Null where a call has no sound and picture.
final callMediaProvider = Provider<OpenMedia?>((ref) => callMediaSupported ? RtcSession.new : null);

/// The call that rings for the person now, or null.
final incomingCallProvider = NotifierProvider.autoDispose<IncomingCall, DirectCall?>(IncomingCall.new);

class IncomingCall extends Notifier<DirectCall?> {
  @override
  DirectCall? build() {
    ref.watch(accountIdProvider);
    final reader = LiveReader(
      ref.watch(liveProvider),
      const LiveInterest({'call'}),
      _read,
      unheard: const Duration(seconds: 3),
    );
    ref.onDispose(reader.close);
    unawaited(Future.microtask(reader.refresh));
    return null;
  }

  BuddyService get _service => ref.read(buddyServiceProvider);

  Future<void> _read() async {
    try {
      final call = DirectCall.read(await _service.callIncoming());
      if (!ref.mounted) return;
      final rings = call?.phase == CallPhase.ringing ? call : null;
      if (rings?.id != state?.id) state = rings;
    } catch (_) {
      // The next change asks again.
    }
  }

  /// Answers it. The call goes on in [callProvider].
  Future<DirectCall?> accept() async {
    final call = state;
    if (call == null) return null;
    state = null;
    final answered = DirectCall.read(await _service.callAccept(call.id)) ?? call;
    return answered.calling(answered.peer.isEmpty ? call.peerName : answered.peer);
  }

  Future<void> decline() async {
    final call = state;
    if (call == null) return;
    state = null;
    await _service.callDecline(call.id).then((_) {}, onError: (_) {});
  }
}

/// How far the sound and picture of a call are.
enum CallMedia { none, connecting, connected, unavailable, offerFailed, signalFailed }

/// The call on the screen.
@freezed
abstract class OpenCall with _$OpenCall {
  const factory OpenCall({
    required DirectCall call,
    @Default(CallMedia.none) CallMedia media,

    /// What went wrong with [media].
    @Default('') String trouble,
    RtcSession? session,
    @Default(false) bool muted,
    @Default(false) bool cameraOff,
  }) = _OpenCall;
}

/// Sets a call up with the other device and keeps it until one of the two ends
/// it. It is given the call as it was started or answered.
class CallNotifier extends Notifier<OpenCall> {
  CallNotifier(this._opened);

  final ({DirectCall call, bool incoming}) _opened;

  final _heard = <String>{};
  LiveReader? _reader;
  RtcSession? _session;
  String _since = '';
  bool _mediaAsked = false, _offered = false;

  /// Ways to reach the other device that came before its offer or answer: they
  /// mean nothing until that is known. Null once it is.
  List<String>? _early = [];

  /// The node takes a call as lost when it hears from neither device for two
  /// minutes.
  static const _stillHere = Duration(seconds: 15);

  BuddyService get _service => ref.read(buddyServiceProvider);
  String get _id => _opened.call.id;

  @override
  OpenCall build() {
    final reader = _reader = LiveReader(
      ref.watch(liveProvider),
      LiveInterest(const {'call'}, id: _id),
      _read,
      unheard: const Duration(seconds: 1),
      rest: Duration.zero,
    );
    final stillHere = Timer.periodic(_stillHere, (_) => reader.refresh());
    ref
      ..onDispose(stillHere.cancel)
      ..onDispose(reader.close)
      ..onDispose(() => unawaited(_session?.dispose()));
    unawaited(Future.microtask(reader.refresh));
    return OpenCall(call: _opened.call);
  }

  Future<void> _read() async {
    try {
      final answer = await _service.callPoll(_id, since: _since);
      final call = DirectCall.read(answer);
      if (!ref.mounted || call == null) return;
      state = state.copyWith(call: call.calling(_opened.call.peer));
      switch (call.phase) {
        case CallPhase.ringing:
          break;
        case CallPhase.ended:
          await _stop();
        case CallPhase.active:
          await _startMedia();
          await _offer();
          for (final s in answer['signals'] as List? ?? const []) {
            if (s is Map) await _hear(CallSignal.fromJson(s.cast<String, dynamic>()));
          }
      }
    } catch (_) {
      // Asked again with the next change or in a few seconds.
    }
  }

  Future<void> _stop() async {
    _reader?.close();
    final session = _session;
    _session = null;
    if (ref.mounted) state = state.copyWith(session: null);
    await session?.dispose();
  }

  Future<void> _startMedia() async {
    final open = ref.read(callMediaProvider);
    if (_mediaAsked || open == null) return;
    _mediaAsked = true;
    state = state.copyWith(media: CallMedia.connecting);
    final session = open(video: _opened.call.video, iceServers: _opened.call.iceServers)
      ..onLocalSignal = (kind, payload) => unawaited(_say(kind, payload).then((_) {}, onError: (_) {}));
    try {
      await session.startLocal();
      if (!ref.mounted || state.call.phase == CallPhase.ended) return await session.dispose();
      _session = session;
      state = state.copyWith(session: session);
    } catch (e) {
      await session.dispose();
      _trouble(CallMedia.unavailable, e);
    }
  }

  Future<void> _say(String kind, String payload) => _service.callSignal(_id, kind: kind, payload: payload);

  void _trouble(CallMedia media, Object e) {
    if (ref.mounted) state = state.copyWith(media: media, trouble: '$e');
  }

  /// The one who calls makes the offer; the other device answers it.
  Future<void> _offer() async {
    final session = _session;
    if (session == null || _offered || _opened.incoming) return;
    _offered = true;
    try {
      await _say('offer', await session.createOffer());
    } catch (e) {
      _offered = false;
      _trouble(CallMedia.offerFailed, e);
    }
  }

  Future<void> _hear(CallSignal s) async {
    final session = _session;
    if (session == null || s.payload.isEmpty) return;
    _since = s.at;
    if (!_heard.add(s.id)) return;
    try {
      switch (s.kind) {
        case 'offer' when _opened.incoming && _early != null:
          final answer = await session.acceptOffer(s.payload);
          await _met(session);
          await _say('answer', answer);
        case 'answer' when !_opened.incoming && _early != null:
          await session.setAnswer(s.payload);
          await _met(session);
        case 'ice':
          _early == null ? await session.addIce(s.payload) : _early!.add(s.payload);
      }
    } catch (e) {
      _trouble(CallMedia.signalFailed, e);
    }
  }

  /// The other device's offer or answer is known.
  Future<void> _met(RtcSession session) async {
    final early = _early ?? const <String>[];
    _early = null;
    for (final ice in early) {
      await session.addIce(ice);
    }
    if (ref.mounted) state = state.copyWith(media: CallMedia.connected);
  }

  // ---- what the person does ----

  Future<void> hangUp() async {
    try {
      await _service.callEnd(_id);
    } finally {
      await _stop();
    }
  }

  Future<void> mute(bool on) async {
    await _session?.setMuted(on);
    if (ref.mounted) state = state.copyWith(muted: on);
  }

  Future<void> cameraOff(bool on) async {
    await _session?.setCameraOff(on);
    if (ref.mounted) state = state.copyWith(cameraOff: on);
  }
}

final callProvider = NotifierProvider.autoDispose
    .family<CallNotifier, OpenCall, ({DirectCall call, bool incoming})>(CallNotifier.new);
