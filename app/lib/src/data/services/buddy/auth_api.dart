import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/network/api_client.dart';
import '../../../core/network/device_meta.dart';
import '../../../core/network/session_store.dart';
import '../../../core/platform/platform_mode.dart';
import 'buddy_api.dart';

/// Sign up, sign in and the signed-in devices.
mixin AuthApi on BuddyApi {
  /// [inviteCode]: needed while the node takes new people by invitation only
  /// (`auth.config` `signup: invite`).
  Future<Session> register({
    required String handle,
    required String email,
    required String password,
    String inviteCode = '',
  }) async {
    final resp = await client.call('auth', 'register', body: {
      'handle': handle,
      'email': email,
      'password': password,
      if (inviteCode.trim().isNotEmpty) 'invite_code': inviteCode.trim(),
      ...PlatformMode.authField,
    }, anonymous: true);
    return _adopt(_sessionFrom(resp.body as Map<String, dynamic>));
  }

  Future<Session> login({
    required String account,
    required String password,
  }) async {
    final resp = await client.call('auth', 'login', body: {
      'account': account,
      'password': password,
      ...PlatformMode.authField,
    }, anonymous: true);
    return _adopt(_sessionFrom(resp.body as Map<String, dynamic>));
  }

  /// [inviteCode] lets a first Google or Apple sign-in make an account while
  /// the node is by invitation.
  Future<Session> oauth(String provider, String identityToken,
      {String inviteCode = ''}) async {
    if (provider != 'google' && provider != 'apple') {
      throw ArgumentError.value(provider, 'provider');
    }
    final response = await client.call('auth', 'oauth_$provider', body: {
      if (provider == 'google') 'id_token': identityToken,
      if (provider == 'apple') 'identity_token': identityToken,
      if (inviteCode.trim().isNotEmpty) 'invite_code': inviteCode.trim(),
      ...PlatformMode.authField,
    }, anonymous: true);
    return _adopt(_sessionFrom((response.body as Map).cast<String, dynamic>()));
  }

  Future<Session?> verifyEmail({
    required String email,
    required String code,
    String password = '',
  }) async {
    final result = await actionMap('auth', 'verify_email', body: {
      'email': email,
      'code': code,
      if (password.isNotEmpty) 'password': password,
      ...PlatformMode.authField,
    }, anonymous: true);
    final token = result['token'] as String? ?? '';
    if (token.isEmpty) return null;
    return _adopt(_sessionFrom(result));
  }

  /// Trades a single sign-on handoff for a session (once).
  Future<Session> ssoComplete(String handoff) async {
    final result = await actionMap('enterprise', 'sso_complete',
        body: {'handoff': handoff}, anonymous: true);
    return _adopt(_sessionFrom(result));
  }

  /// Makes a freshly obtained session the client's identity, so the following
  /// requests carry its bearer token and signature (without this, calls made
  /// right after logging in were unauthenticated until the app restarted).
  Session _adopt(Session s) {
    client.session = s;
    unawaited(_stampDeviceMeta());
    return s;
  }

  Future<void> _stampDeviceMeta() async {
    try {
      await sessionUpdate(meta: thisDeviceMeta());
    } catch (_) {}
  }

  /// Whether the signed-in account may use the admin console (`auth.me`).
  Future<bool> fetchIsAdmin() async {
    final me = await actionMap('auth', 'me');
    return me['is_admin'] == true;
  }

  Future<void> logout() async {
    final account = client.session?.accountId;
    try {
      await client.call('auth', 'logout');
    } catch (_) {}
    // Everything this device kept of the account (offline cache, opened files and pictures) goes with the
    // sign-out; the next person to sign in starts from nothing of it.
    if (account != null && account.isNotEmpty) {
      try {
        await client.cache?.wipe(account);
      } catch (_) {}
    }
    await SessionStore.clear();
    client.session = null;
  }

  Future<void> restoreSession() async {
    final stored = await SessionStore.load();
    if (stored != null) {
      client.session = stored;
      unawaited(_stampDeviceMeta());
    }
  }

  /// The platform this client is for (see [PlatformMode]): its name and
  /// published frontend. Needs no sign-in.
  Future<PlatformInfo> platformInfo([String? slug]) async {
    final result = await actionMap('developer', 'platform_frontend',
        body: {'platform': slug ?? PlatformMode.slug});
    return PlatformInfo.fromJson(result);
  }

  /// Wakes the computer behind platform [slug]'s published frontend and
  /// reports `{state, ready, error, retry_after_ms}`, waiting up to [wait] for
  /// the wake to finish. Anyone may wake it, so it carries no session.
  Future<Map<String, dynamic>> platformWake(String slug,
      {Duration wait = const Duration(seconds: 15)}) async {
    final base = client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final res = await http
        .post(Uri.parse(
            '$base/v1/platforms/$slug/app/_decillion/wake?wait=${wait.inSeconds}'))
        .timeout(wait + const Duration(seconds: 30));
    final decoded = res.body.isEmpty ? null : jsonDecode(res.body);
    final map =
        decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
    if (res.statusCode >= 400) {
      throw ApiException('${map['code'] ?? 'ERROR'}',
          '${map['error'] ?? 'The platform could not be woken'}',
          status: res.statusCode);
    }
    return map;
  }

  static Session _sessionFrom(Map<String, dynamic> json) => Session(
        platformId: json['platform_id'] as String? ?? '',
        accountId: json['account_id'] as String? ?? '',
        handle: json['handle'] as String? ?? '',
        token: json['token'] as String? ?? '',
        privateKey: json['private_key'] as String? ?? '',
        publicKey: json['public_key'] as String? ?? '',
        sessionId: json['session_id'] as String? ?? '',
        homeSpaceId: json['home_space_id'] as String? ?? '',
      );

  /// Every place this account is signed in (`auth.sessions_list`).
  Future<({List<DeviceSession> sessions, String sessionId})> sessionsList() async {
    final result = await actionMap('auth', 'sessions_list');
    final list = result['sessions'] as List? ?? const [];
    return (
      sessions: list
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => DeviceSession.fromJson(e.cast<String, dynamic>()))
          .toList(),
      sessionId: '${result['session_id'] ?? ''}',
    );
  }

  /// Revoke one session, every other session, or all sessions.
  Future<int> sessionRevoke({
    String? session,
    bool others = false,
    bool all = false,
  }) async {
    final result = await actionMap('auth', 'session_revoke', body: {
      if (session != null && session.isNotEmpty) 'session': session,
      if (others) 'others': true,
      if (all) 'all': true,
    });
    return (result['revoked'] as num?)?.toInt() ?? 0;
  }

  /// Update device metadata on this or another session.
  Future<void> sessionUpdate({
    Map<String, dynamic>? meta,
    String? session,
  }) async {
    await actionMap('auth', 'session_update', body: {
      if (session != null && session.isNotEmpty) 'session': session,
      'meta': meta ?? thisDeviceMeta(),
    });
  }

  /// This device session's metadata tree (`auth.session_metadata_view`).
  Future<Map<String, dynamic>> sessionMetadataView({String? session}) async {
    final result = await actionMap('auth', 'session_metadata_view', body: {
      if (session != null && session.isNotEmpty) 'session': session,
    });
    final tree = result['tree'];
    return tree is Map ? tree.cast<String, dynamic>() : <String, dynamic>{};
  }

  Future<void> sessionMetadataPatch(
    List<Map<String, dynamic>> patch, {
    String? session,
  }) async {
    await actionMap('auth', 'session_metadata_patch', body: {
      'patch': patch,
      if (session != null && session.isNotEmpty) 'session': session,
    });
  }

  Future<void> sessionMetadataReplace(
    Map<String, dynamic> tree, {
    String? session,
  }) async {
    await actionMap('auth', 'session_metadata_replace', body: {
      'tree': tree,
      if (session != null && session.isNotEmpty) 'session': session,
    });
  }
}
