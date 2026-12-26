import 'protocol.dart';

/// The contract every transport implements.
abstract class GodotBinding {
  /// Whether a real engine is behind this binding. False for [MockGodotBinding],
  /// which is the cue for `Scene3D` to draw its placeholder.
  bool get isLive;

  /// Send a batch of ops in one crossing and return their replies, in order.
  ///
  /// Implementations may reply with nulls for ops that carry no result — the
  /// controller only reads positions it knows produce a value.
  Future<List<Wire>> send(List<Op> ops);

  /// Send a batch without awaiting replies. The hot path: property writes,
  /// node creation, transform updates.
  void post(List<Op> ops);

  /// Bind a `Scene3D` surface to a viewport rooted at [mountHandle].
  Future<void> mountSurface(int surfaceId, int mountHandle);

  /// Release a surface's viewport when its widget is disposed.
  Future<void> releaseSurface(int surfaceId);

  /// Signal callbacks arriving from the engine.
  set onSignal(GodotSignalDispatch? handler);

  /// Transport diagnostics (`{pushed, polls, drained}`), when available.
  Future<Map<String, Object?>?> stats() async => null;

  void dispose() {}
}

/// A callback delivered from the engine: a connected signal fired.
typedef GodotSignalDispatch = void Function(int callbackId, List<Object?> args);
