import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/network/api_client.dart';
import '../../core/network/session_store.dart';
import 'federated_sign_in.dart';
import 'node.dart';
import 'push_notification_service.dart';
import 'tooti_service.dart';

part 'session.freezed.dart';

/// Who is signed in on this device.
@freezed
abstract class SessionState with _$SessionState {
  const factory SessionState({
    Session? session,

    /// The session kept on the device has been looked for.
    @Default(false) bool ready,

    /// A sign-in or a sign-up is on its way.
    @Default(false) bool busy,

    /// Why the last one failed, for the person.
    String? error,

    /// The node says this account administers it.
    @Default(false) bool isAdmin,

    /// The account's picture: a stored file's id, "" when none.
    @Default('') String avatar,
  }) = _SessionState;

  const SessionState._();

  bool get isLoggedIn => session?.isLoggedIn ?? false;

  /// The signed-in account, "" when nobody is.
  String get accountId => isLoggedIn ? session!.accountId : '';
}

/// Tells the node where to reach this device while the app is closed.
final pushNotificationsProvider = Provider<PushNotificationService>(
  (ref) => PushNotificationService(ref.watch(tootiServiceProvider)),
);

/// Signs people in and out.
class SessionNotifier extends Notifier<SessionState> {
  late TootiService _service;
  PushNotificationService get _notifications => ref.read(pushNotificationsProvider);

  @override
  SessionState build() {
    _service = ref.watch(tootiServiceProvider);
    _restore();
    return const SessionState();
  }

  Future<void> _restore() async {
    try {
      await _service.restoreSession();
      if (!ref.mounted) return;
      // Whoever signed in meanwhile stays.
      state = state.copyWith(session: state.session ?? _service.session);
      if (state.isLoggedIn) {
        await refreshRole();
        await _quietly(_notifications.sync);
      }
    } catch (_) {}
    if (ref.mounted) state = state.copyWith(ready: true);
  }

  Future<bool> login(String account, String password) =>
      _signIn(() => _service.login(account: account, password: password));

  Future<bool> oauth(String provider, String identityToken, {String inviteCode = ''}) =>
      _signIn(() => _service.oauth(provider, identityToken, inviteCode: inviteCode));

  /// Makes the account. With [verifyFirst] (a node that signs a new account
  /// in only once its email is verified) it is not signed in: the caller has
  /// the email verified and [adopt]s the session `verify_email` returns.
  Future<bool> register(
    String handle,
    String email,
    String password, {
    String inviteCode = '',
    bool verifyFirst = false,
  }) => _signIn(
    () => _service.register(handle: handle, email: email, password: password, inviteCode: inviteCode),
    keep: !verifyFirst,
  );

  Future<bool> _signIn(Future<Session> Function() make, {bool keep = true}) async {
    state = state.copyWith(busy: true, error: null);
    try {
      final session = await make();
      if (keep) {
        await adopt(session);
      } else {
        _service.client.session = null;
      }
      state = state.copyWith(busy: false);
      return true;
    } catch (e) {
      state = state.copyWith(busy: false, error: _describe(e));
      return false;
    }
  }

  /// Signs in with a session the node has made.
  Future<void> adopt(Session session) async {
    await SessionStore.save(session);
    state = state.copyWith(session: session);
    await refreshRole();
    // Being signed in does not depend on notifications.
    await _quietly(_notifications.enable);
  }

  /// Reads the account's role from the server so admin-only surfaces stay
  /// hidden unless the backend says this account is an admin, and its avatar.
  Future<void> refreshRole() async {
    final account = state.accountId;
    var isAdmin = false, avatar = '';
    try {
      isAdmin = await _service.fetchIsAdmin();
    } catch (_) {}
    try {
      avatar = await _service.fetchMyAvatar();
    } catch (_) {}
    // Someone else, or nobody, may be signed in by now.
    if (ref.mounted && state.accountId == account) state = state.copyWith(isAdmin: isAdmin, avatar: avatar);
  }

  /// Sets (a stored picture's id) or clears ("") the account's avatar.
  Future<void> setAvatar(String fileId) async {
    await _service.setMyAvatar(fileId);
    state = state.copyWith(avatar: fileId);
  }

  Future<void> logout() async {
    await _quietly(_notifications.disable);
    await _quietly(FederatedSignIn.instance.signOutGoogle);
    await _service.logout();
    state = const SessionState(ready: true);
  }

  static Future<void> _quietly(Future<void> Function() run) async {
    try {
      await run();
    } catch (_) {}
  }

  /// What a failed sign-in says to the person: the node's own words, without
  /// the error code it leads with (`PERMISSION_DENIED: …`).
  static String _describe(Object e) {
    if (e is ApiException) {
      final message = e.message.replaceFirst(RegExp(r'^[A-Z_]+:\s*'), '');
      return message.isEmpty ? e.toString() : message;
    }
    return e.toString();
  }
}

/// Who is signed in.
final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

/// The signed-in account, "" when nobody is. What belongs to a person watches
/// it and starts empty for the next one.
final accountIdProvider = Provider<String>((ref) => ref.watch(sessionProvider.select((s) => s.accountId)));
