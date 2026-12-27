import '../../../core/l10n/l10n.dart';
import '../../../domain/models/chat_summary.dart';

enum CallPhase { ringing, active, ended }

/// A voice or video call between two people, as the node has it.
class DirectCall {
  const DirectCall({
    required this.id,
    this.peer = '',
    this.video = false,
    this.phase = CallPhase.ringing,
    this.endReason = '',
    this.iceServers = const [],
  });

  /// Reads the answer of a `users.call_*` action; null when it holds no call.
  static DirectCall? read(Map<String, dynamic> answer) {
    final call = answer['call'];
    if (call is! Map || '${call['id'] ?? ''}'.isEmpty) return null;
    final caller = answer['caller'];
    return DirectCall(
      id: '${call['id']}',
      peer: caller is Map ? ChatPeer.fromJson(caller.cast<String, dynamic>()).displayName : '',
      video: call['video'] == true,
      phase: CallPhase.values.asNameMap()['${call['state']}'] ?? CallPhase.ringing,
      endReason: '${call['end_reason'] ?? ''}',
      iceServers: [
        for (final s in answer['ice_servers'] as List? ?? const [])
          if (s is Map) s.cast<String, dynamic>(),
      ],
    );
  }

  final String id;

  /// The name of the other side, "" when the node did not say it.
  final String peer;
  final bool video;
  final CallPhase phase;

  /// Why it ended ("missed", "declined", ...).
  final String endReason;

  /// Servers that help the two devices find each other.
  final List<Map<String, dynamic>> iceServers;

  String get peerName => peer.isEmpty ? appL10n.incomingCall : peer;

  DirectCall calling(String peer) =>
      DirectCall(id: id, peer: peer, video: video, phase: phase, endReason: endReason, iceServers: iceServers);
}

/// A message one device leaves for the other while they set the call up.
class CallSignal {
  const CallSignal({required this.id, required this.kind, required this.payload, required this.at});

  factory CallSignal.fromJson(Map<String, dynamic> j) => CallSignal(
    id: '${j['id'] ?? ''}',
    kind: '${j['kind'] ?? ''}',
    payload: '${j['payload'] ?? ''}',
    at: '${j['created_at'] ?? ''}',
  );

  final String id;

  /// "offer", "answer" or "ice" (a way to reach the device).
  final String kind;
  final String payload;

  /// When it was left, exactly as the node writes it: it asks for later ones
  /// with the same words.
  final String at;
}
