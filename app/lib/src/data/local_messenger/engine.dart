import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../core/brand/brand.dart';
import '../../core/l10n/l10n.dart';
import '../../core/storage/secure_kv_store.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_json.dart';
import '../../domain/models/messenger_login.dart';
import '../../domain/models/messenger_message.dart';
import 'broker.dart';
import 'host_policy.dart';
import 'protocol.dart';
import 'room_sync.dart';
import 'rpc.dart';
import 'sandbox_html.dart';

/// The room of agents the node linked to a chat (`messenger.local_rooms_sync` answers it for each entry it kept).
class RoomLink {
  const RoomLink({required this.id, required this.spaceId, required this.roomId, required this.threadKey});
  final String id;
  final String spaceId;
  final String roomId;
  final String threadKey;
  factory RoomLink.fromJson(Map<String, dynamic> j) => RoomLink(
    id: '${j['id']}',
    spaceId: '${j['space_id'] ?? ''}',
    roomId: '${j['room_id'] ?? ''}',
    threadKey: '${j['thread_key'] ?? ''}',
  );
}

typedef RoomSyncSink = Future<List<RoomLink>> Function(List<RoomEntry> upsert, List<String> remove);

class EngineDeps {
  EngineDeps({
    required this.registry,
    required this.runtime,
    required this.sandbox,
    required this.net,
    required this.kv,
    required this.random,
    this.assets,
    this.relayNet,
    this.nodeFetch,
    this.nodeForget,
    this.trustedKeys = const [],
    this.roomSync,
    this.roomLinks,
    this.readyTimeout = const Duration(seconds: 15),
    this.syncDelay = const Duration(seconds: 2),
  });

  final List<PluginBundle> registry;

  /// The sandbox runtime (`runtime_source.dart`).
  final String runtime;

  /// Reads a shipped asset (a plugin's `.wasm`) by name. Absent: a plugin that needs one is refused.
  final Future<Uint8List> Function(String name)? assets;
  final SandboxFactory sandbox;
  final DeviceNet net;

  /// The web build: requests of `web: "relay"` plugins go through the node, which makes them with the headers the plugin wrote.
  final DeviceNet? relayNet;

  /// A net whose requests the node's kept browser makes, for plugins whose manifest has `via` (`node_browser_net.dart`). Absent: those plugins cannot make requests.
  final DeviceNet Function(PluginVia via)? nodeFetch;

  /// Tells the node to forget the person's kept browser for a site (when the account is disconnected).
  final Future<void> Function(String site)? nodeForget;
  final SecureKV kv;
  final List<String> trustedKeys;
  final Uint8List Function(int n) random;

  /// Sends the room list entries to the node. Absent: local mode works, nothing syncs.
  final RoomSyncSink? roomSync;
  final Future<List<RoomLink>> Function()? roomLinks;
  final Duration readyTimeout;
  final Duration syncDelay;
}

class _Account {
  _Account(this.id, this.network, this.label);
  final String id;
  final String network;
  final String label;
  Json toJson() => {'id': id, 'network': network, 'label': label};
}

class _Live {
  _Live(this.rpc, this.broker, this.bundle, this.account, this.ready);
  final RpcPeer rpc;
  final Broker broker;
  final PluginBundle bundle;
  final String account;
  final Future<void> ready;
  String network = '';
}

class _ChatRec {
  _ChatRec(this.chat, this.account, this.native);
  Json chat; // the node's chat JSON
  final String account;
  final String native;
}

/// What a sign-in step answers: a step, "still working", or "that input was wrong".
sealed class LocalLoginAnswer {
  const LocalLoginAnswer();
}

class LocalStep extends LocalLoginAnswer {
  const LocalStep(this.platform, this.step, this.raw);
  final String platform;
  final LoginStep step;

  /// The step as the plugin gave it (the node's step JSON), for a sign-in the node's browser does on this device's behalf.
  final Map<String, dynamic> raw;
}

class LocalPending extends LocalLoginAnswer {
  const LocalPending();
}

class LocalBadInput extends LocalLoginAnswer {
  const LocalBadInput(this.message);
  final String message;
}

const _accountsKey = 'lm.accounts';
const _devKey = 'lm.devkey';
const _prefsKey = 'lm.prefs';

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
Uint8List _unhex(String s) =>
    Uint8List.fromList([for (var i = 0; i + 1 < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
String _err(Object e) => e is StateError
    ? e.message
    : e is RpcError
    ? e.message
    : '$e';

/// The local messenger: accounts of networks whose clients run on this device. It owns the plugins'
/// sandboxes, drives their login, keeps the chat list the app shows, and tells the node only the room
/// entries of `room_sync.dart`. A port of the Expo client's `engine.ts`, with the same behaviour.
class LocalMessengerEngine {
  LocalMessengerEngine(this._d);
  final EngineDeps _d;

  var _accounts = <_Account>[];
  final _live = <String, _Live>{};
  final _logins = <String, _Live>{};
  final _chats = <String, _ChatRec>{};
  final _events = StreamController<GatewayEvent>.broadcast();
  var _deviceKey = Uint8List(32);
  var _sent = <String, String>{};
  final _links = <String, RoomLink>{};
  var _prefs = <String, Json>{};
  Timer? _syncTimer;
  var _started = false;
  final _restarts = <String, int>{};
  final _assetCache = <String, Future<Uint8List>>{};

  /// The reason an account is not working, by account id.
  final problems = <String, String>{};

  Stream<GatewayEvent> get events => _events.stream;

  // ── start-up ──
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final key = await _d.kv.get(_devKey);
    if (key != null && RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
      _deviceKey = _unhex(key);
    } else {
      _deviceKey = _d.random(32);
      await _d.kv.set(_devKey, _hex(_deviceKey));
    }
    _accounts = [
      for (final a in jsonDecode(await _d.kv.get(_accountsKey) ?? '[]') as List)
        _Account('${a['id']}', '${a['network']}', '${a['label']}'),
    ];
    _prefs = {
      for (final e in (jsonDecode(await _d.kv.get(_prefsKey) ?? '{}') as Map).entries)
        '${e.key}': (e.value as Map).cast<String, dynamic>(),
    };
    unawaited(
      _d.roomLinks?.call().then((rs) {
        for (final r in rs) {
          _links[r.id] = r;
        }
      }, onError: (Object _) {}),
    );
    await Future.wait([for (final a in _accounts) _connect(a).catchError((Object e) => problems[a.id] = _err(e))]);
  }

  Future<PluginBundle> _bundleFor(String network) async {
    final b = _d.registry.where((p) => p.manifest.network == network).firstOrNull;
    if (b == null) throw StateError('There is no on-device plugin for $network.');
    final bad = await verifyBundle(b, _d.trustedKeys);
    if (bad != null) throw StateError('The ${b.manifest.name} plugin was refused (${bad.name}).');
    return b;
  }

  AssetSource? _assetOf(PluginBundle b) {
    final w = b.manifest.wasm;
    if (w == null) return null;
    return AssetSource(w.asset, () {
      return _assetCache.putIfAbsent(w.asset, () async {
        final load = _d.assets;
        if (load == null) throw StateError('The ${b.manifest.name} core is not available on this device.');
        final bytes = await load(w.asset);
        if (bytes.length != w.bytes || crypto.sha256.convert(bytes).toString() != w.sha256) {
          throw StateError('The ${b.manifest.name} core did not match its hash and was refused.');
        }
        return bytes;
      })..catchError((Object _) {
        _assetCache.remove(w.asset);
        return Uint8List(0);
      });
    });
  }

  DeviceNet _netFor(PluginManifest m) {
    final via = m.via;
    if (via != null) return _d.nodeFetch != null ? _d.nodeFetch!(via) : const _NoNodeBrowser();
    return m.web == 'relay' && _d.relayNet != null ? _d.relayNet! : _d.net;
  }

  _Live _spawn(PluginBundle bundle, String account, void Function(String name, Object? data) onEvent) {
    final transport = _d.sandbox(sandboxHtml(_d.runtime, bundle.source, wasm: bundle.manifest.wasm != null));
    final ready = Completer<void>();
    final timer = Timer(_d.readyTimeout, () {
      if (!ready.isCompleted) ready.completeError(StateError('The plugin did not start.'));
    });
    Broker? broker;
    late final RpcPeer rpc;
    rpc = RpcPeer(transport, (m, p) => broker!.handle(m, p), (n, data) {
      if (n == 'ready') {
        timer.cancel();
        if (!ready.isCompleted) ready.complete();
      } else if (n == 'error') {
        timer.cancel();
        if (!ready.isCompleted) ready.completeError(StateError('The plugin could not start: $data'));
      } else {
        onEvent(n, data);
      }
    });
    broker = Broker(
      manifest: bundle.manifest,
      account: account,
      net: _netFor(bundle.manifest),
      kv: _d.kv,
      asset: _assetOf(bundle),
      pushSocket: (e) => rpc.emit('ws', e),
    );
    transport.onDead(() {
      broker!.dispose();
      if (!ready.isCompleted) ready.completeError(StateError("The plugin's web view was closed by the system."));
      unawaited(_restart(account));
    });
    // A start that fails must not leave an unhandled error behind.
    ready.future.catchError((Object _) {});
    return _Live(rpc, broker, bundle, account, ready.future);
  }

  // ── login (the same step shape as the node's bridges, so the login sheet needs nothing new) ──

  /// One entry per on-device plugin, in the node's platform shape plus the on-device accounts.
  List<MessengerPlatform> platforms() => [
    for (final b in _d.registry)
      MessengerPlatform(
        id: b.manifest.network,
        name: b.manifest.name,
        state: 'up',
        support: 'on this device',
        flows: [for (final f in b.manifest.flows) LoginFlow.fromJson(f)],
        logins: [
          for (final a in _accounts.where((a) => a.network == b.manifest.network))
            MessengerLogin(
              id: a.id,
              name: a.label,
              state: problems.containsKey(a.id)
                  ? 'error'
                  : _live.containsKey(a.id)
                  ? 'CONNECTED'
                  : 'CONNECTING',
              platform: a.network,
            ),
        ],
        error:
            [
              for (final a in _accounts.where((a) => a.network == b.manifest.network && problems.containsKey(a.id)))
                problems[a.id]!,
            ].firstOrNull ??
            '',
        onDevice: true,
      ),
  ];

  Future<LocalStep> loginStart(String network, String flow) async {
    final bundle = await _bundleFor(network);
    final id = 'acct_${_hex(_d.random(8))}';
    final inst = _spawn(bundle, id, (n, d) => _onEvent(id, n, d))..network = network;
    _logins[id] = inst;
    try {
      await inst.ready;
      final a = await inst.rpc.request<Object?>('loginStart', {'flow': flow});
      return await _answer(id, a as Map<String, dynamic>) as LocalStep;
    } catch (_) {
      await _cancelLogin(id);
      rethrow;
    }
  }

  Future<LocalLoginAnswer> loginStep(String process, String stepId, String type, Map<String, dynamic> data) async {
    final inst = _logins[process];
    if (inst == null) throw StateError(appL10n.data('This sign-in has ended. Start again.'));
    Object? a;
    try {
      a = await inst.rpc.request<Object?>('loginStep', {
        'step_id': stepId,
        'type': type,
        'data': data,
      }, const Duration(seconds: 120));
    } catch (_) {
      // A refusal of the network ends this login, as with a bridge: the sheet says why and offers "Start again".
      await _cancelLogin(process);
      rethrow;
    }
    if (a is Map && a['pending'] == true) return const LocalPending();
    if (a is Map && a['bad_input'] != null) return LocalBadInput('${a['bad_input']}');
    return _answer(process, a as Map<String, dynamic>);
  }

  Future<LocalLoginAnswer> _answer(String id, Map<String, dynamic> a) async {
    final inst = _logins[id]!;
    final stepJson = {...a, 'process_id': id};
    final step = LoginStep.fromJson(stepJson, platform: inst.network);
    if (step.type != 'complete') return LocalStep(inst.network, step, stepJson);
    // Signed in: the plugin has already handed its session to secure storage (`session` event). Keep the account and go live.
    _logins.remove(id);
    final label = step.loginId.isNotEmpty ? step.loginId : inst.bundle.manifest.name;
    final account = _Account(id, inst.network, label);
    _accounts.add(account);
    await _d.kv.set(_accountsKey, jsonEncode([for (final x in _accounts) x.toJson()]));
    _live[id] = inst;
    unawaited(_attach(account, inst).catchError((Object e) => problems[id] = _err(e)));
    return LocalStep(inst.network, step, stepJson);
  }

  Future<void> loginCancel(String process) => _cancelLogin(process);

  Future<void> _cancelLogin(String id) async {
    final inst = _logins.remove(id);
    if (inst == null) return;
    await inst.rpc.request<Object?>('loginCancel', {}, const Duration(seconds: 3)).catchError((Object _) => null);
    inst.broker.dispose();
    inst.rpc.close();
    await inst.broker.wipe().catchError((Object _) {});
    await _d.kv.del('lm.$id.session').catchError((Object _) {});
  }

  /// Disconnect: the network is told if it can be, then every trace of the account on this device goes.
  Future<int> logout(String network, String login) async {
    final account = _accounts.where((a) => a.id == login && a.network == network).firstOrNull;
    if (account == null) return 0;
    final inst = _live.remove(account.id);
    await inst?.rpc.request<Object?>('disconnect', {}, const Duration(seconds: 5)).catchError((Object _) => null);
    inst?.broker.dispose();
    inst?.rpc.close();
    final bundle = await _bundleFor(network);
    final broker =
        inst?.broker ??
        Broker(manifest: bundle.manifest, account: account.id, net: _d.net, kv: _d.kv, asset: null, pushSocket: (_) {});
    await broker.wipe();
    await _d.kv.del('lm.${account.id}.session');
    final via = bundle.manifest.via;
    if (via != null && !_accounts.any((a) => a.id != account.id && a.network == network)) {
      await _d.nodeForget?.call(via.site).catchError((Object _) {});
    }
    _accounts.removeWhere((a) => a.id == account.id);
    await _d.kv.set(_accountsKey, jsonEncode([for (final x in _accounts) x.toJson()]));
    var n = 0;
    for (final id in [
      for (final e in _chats.entries)
        if (e.value.account == account.id) e.key,
    ]) {
      _chats.remove(id);
      _prefs.remove(id);
      _emit(GatewayEvent('chat_remove', chatId: id));
      n++;
    }
    // What the person set on its chats goes with the account.
    if (_prefs.isNotEmpty) {
      await _d.kv.set(_prefsKey, jsonEncode(_prefs));
    } else {
      await _d.kv.del(_prefsKey);
    }
    problems.remove(account.id);
    _scheduleSync();
    return n;
  }

  // ── a connected account ──
  Future<void> _connect(_Account account) async {
    final bundle = await _bundleFor(account.network);
    final inst = _spawn(bundle, account.id, (n, d) => _onEvent(account.id, n, d))..network = account.network;
    _live[account.id] = inst;
    await _attach(account, inst);
  }

  Future<void> _attach(_Account account, _Live inst) async {
    await inst.ready;
    final raw = await _d.kv.get('lm.${account.id}.session');
    await inst.rpc.request<Object?>('connect', {
      'session': raw == null ? null : jsonDecode(raw),
    }, const Duration(seconds: 60));
    problems.remove(account.id);
    final list = await inst.rpc.request<List<Object?>>('chats', {}, const Duration(seconds: 60));
    for (final c in list) {
      _ingest(account, inst.bundle, (c as Map).cast<String, dynamic>());
    }
    _emit(GatewayEvent('sync', platform: account.network, state: 'idle', count: list.length));
    _scheduleSync();
  }

  Future<void> _restart(String account) async {
    final a = _accounts.where((x) => x.id == account).firstOrNull;
    final n = (_restarts[account] ?? 0) + 1;
    _live.remove(account);
    if (a == null || n > 5) {
      if (a != null) problems[account] = appL10n.data('The connection was lost. Open Messengers and reconnect.');
      return;
    }
    _restarts[account] = n;
    await Future<void>.delayed(Duration(milliseconds: (1000 * (1 << n)).clamp(0, 30000)));
    try {
      await _connect(a);
      _restarts.remove(account);
    } catch (e) {
      problems[account] = _err(e);
    }
  }

  void _onEvent(String account, String name, Object? raw) {
    final a = _accounts.where((x) => x.id == account).firstOrNull;
    final d = raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};
    switch (name) {
      case 'session':
        // Secrets go to secure storage the moment the plugin has them; the app never keeps them in memory or state.
        unawaited(_d.kv.set('lm.$account.session', jsonEncode(d['session'])));
      case 'chat':
        final inst = _live[account] ?? _logins[account];
        if (a != null && inst != null && d['chat'] is Map) {
          _ingest(a, inst.bundle, (d['chat'] as Map).cast<String, dynamic>());
        }
        _scheduleSync();
      case 'chat_remove':
        final id = chatIdOf(_deviceKey, account, '${d['chat']}');
        if (_chats.remove(id) != null) _emit(GatewayEvent('chat_remove', chatId: id));
        _scheduleSync();
      case 'message':
        final id = chatIdOf(_deviceKey, account, '${d['chat']}');
        final rec = _chats[id];
        if (rec == null || d['message'] is! Map) return;
        final m = _mapMessage(id, (d['message'] as Map).cast<String, dynamic>());
        // The unread count is the plugin's to say (its `chat` event); a message only moves the last message and the activity.
        final ts = (m['ts'] as num?)?.toInt() ?? 0;
        rec.chat = {
          ...rec.chat,
          'last': m,
          'activity_at': ts > ((rec.chat['activity_at'] as num?)?.toInt() ?? 0) ? ts : rec.chat['activity_at'],
        };
        _emit(GatewayEvent('message', chatId: id, message: BridgedMessage.fromJson(m)));
        _scheduleSync();
      case 'typing':
        _emit(
          GatewayEvent(
            'typing',
            chatId: chatIdOf(_deviceKey, account, '${d['chat']}'),
            typing: [for (final t in (d['typing'] as List? ?? const [])) '$t'],
          ),
        );
      case 'status':
        if (d['state'] == 'failed') {
          problems[account] = '${d['reason'] ?? ''}'.isEmpty
              ? appL10n.data('The connection failed.')
              : '${d['reason']}';
        } else {
          problems.remove(account);
        }
        _emit(GatewayEvent('bridge', platform: a?.network ?? '', state: '${d['state']}'));
    }
  }

  Json _mapMessage(String chatId, Json m) => {...m, 'chat_id': chatId};

  void _ingest(_Account account, PluginBundle bundle, Json pc) {
    final id = chatIdOf(_deviceKey, account.id, '${pc['id']}');
    final prev = _chats[id]?.chat;
    final chat = <String, dynamic>{
      'title': pc['title'],
      'topic': pc['topic'],
      'avatar': pc['avatar'],
      'kind': pc['kind'],
      'members': pc['members'],
      'unread': pc['unread'] ?? prev?['unread'] ?? 0,
      'activity_at': pc['activity_at'] ?? prev?['activity_at'] ?? 0,
      'workspace': pc['workspace'],
      if (pc['last'] is Map)
        'last': _mapMessage(id, (pc['last'] as Map).cast<String, dynamic>())
      else if (prev?['last'] != null)
        'last': prev!['last'],
      'id': id,
      'platform': account.network,
      'login_id': account.id,
      'caps': {...bundle.manifest.caps, if (pc['caps'] is Map) ...(pc['caps'] as Map).cast<String, dynamic>()},
      'agent_access': true,
      ..._chosen(id),
      'thread_key': id,
    };
    _chats[id] = _ChatRec(chat, account.id, '${pc['id']}');
    _emit(GatewayEvent('chat', chatId: id, chat: BridgedChat.fromJson(chat)));
  }

  // ── what the conversation uses (the node's `messenger.*` subset) ──
  List<BridgedChat> chats() {
    final out = [for (final r in _chats.values) BridgedChat.fromJson(r.chat)];
    out.sort(
      (a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0) != 0
          ? (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0)
          : b.activityAt.compareTo(a.activityAt),
    );
    return out;
  }

  BridgedChat chat(String id) {
    final r = _chats[id];
    if (r == null) throw StateError('That chat is not on this device.');
    return BridgedChat.fromJson(r.chat);
  }

  ({_ChatRec rec, _Live inst}) _target(String id) {
    final rec = _chats[id];
    final inst = rec == null ? null : _live[rec.account];
    if (rec == null || inst == null) {
      throw StateError('This account is not connected on this device. Open Messengers and reconnect it.');
    }
    return (rec: rec, inst: inst);
  }

  Future<HistoryPage> history(String id, {String before = '', int limit = 40}) async {
    final t = _target(id);
    final r = await t.inst.rpc.request<Map<String, dynamic>>('history', {
      'chat': t.rec.native,
      if (before.isNotEmpty) 'before': before,
      'limit': limit,
    }, const Duration(seconds: 60));
    final cleared = (_prefs[id]?['cleared_at'] as num?)?.toInt() ?? 0;
    final msgs = [
      for (final m in (r['messages'] as List? ?? const []))
        if (((m as Map)['ts'] as num? ?? 0) > cleared)
          BridgedMessage.fromJson(_mapMessage(id, m.cast<String, dynamic>())),
    ];
    return (messages: msgs, next: '${r['next'] ?? ''}', readMark: messengerInt(r['read_mark']));
  }

  Future<String> send(String chat, String text, {String replyTo = '', String editOf = '', String txn = ''}) async {
    final t = _target(chat);
    final r = await t.inst.rpc.request<Map<String, dynamic>>('send', {
      'chat': t.rec.native,
      'text': text,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (editOf.isNotEmpty) 'edit_of': editOf,
      if (txn.isNotEmpty) 'txn': txn,
    }, const Duration(seconds: 60));
    return '${r['event_id'] ?? ''}';
  }

  /// A file. Only for networks whose plugin says its chats take files.
  Future<String> sendMedia(
    String chat,
    Uint8List bytes, {
    required String name,
    required String mime,
    String caption = '',
    String replyTo = '',
    String txn = '',
  }) async {
    final t = _target(chat);
    final caps = BridgedCaps.fromJson(t.rec.chat['caps']);
    if (!caps.files) throw StateError('${t.inst.bundle.manifest.name} chats on this device cannot take files.');
    final max = caps.maxFileBytes > 0 ? caps.maxFileBytes : 8 * 1024 * 1024;
    if (bytes.length > max) {
      throw StateError('That file is larger than ${(max / 1024 / 1024).round()} MB, the most this chat takes.');
    }
    final r = await t.inst.rpc.request<Map<String, dynamic>>('send', {
      'chat': t.rec.native,
      'text': caption,
      if (replyTo.isNotEmpty) 'reply_to': replyTo,
      if (txn.isNotEmpty) 'txn': txn,
      'media': {'name': name, 'mime': mime.isEmpty ? 'application/octet-stream' : mime, 'b64': base64Encode(bytes)},
    }, const Duration(seconds: 180));
    return '${r['event_id'] ?? ''}';
  }

  Future<void> deleteMessage(String chat, String event) async {
    final t = _target(chat);
    await t.inst.rpc.request<Object?>('delete', {'chat': t.rec.native, 'event': event});
  }

  Future<void> react(String chat, String event, String key, {required bool on}) async {
    final t = _target(chat);
    await t.inst.rpc.request<Object?>('react', {'chat': t.rec.native, 'event': event, 'key': key, 'on': on});
  }

  Future<void> markRead(String chat) async {
    final t = _target(chat);
    await t.inst.rpc.request<Object?>('read', {'chat': t.rec.native}).catchError((Object _) => null);
    t.rec.chat = {...t.rec.chat, 'unread': 0};
  }

  // ── the person's own view of a chat ──
  /// Pin, mute, clear: like the node's `chat_prefs` for a cloud chat, they never reach the network.
  Future<BridgedChat> setPrefs(String chat, {bool? pinned, bool? muted, bool? agentAccess, bool clear = false}) async {
    final rec = _chats[chat];
    if (rec == null) throw StateError('That chat is not on this device.');
    final p = {
      ...?_prefs[chat],
      'pinned': ?pinned,
      if (pinned == true && _prefs[chat]?['pinned'] != true) 'pinned_at': DateTime.now().millisecondsSinceEpoch,
      'muted': ?muted,
      'agent_access': ?agentAccess,
      if (clear) 'cleared_at': DateTime.now().millisecondsSinceEpoch,
    };
    _prefs[chat] = p;
    await _d.kv.set(_prefsKey, jsonEncode(_prefs));
    rec.chat = {
      ...rec.chat,
      ..._chosen(chat),
      'agent_access': true,
      // Nothing it held is shown any more, in the list neither.
      if (clear) ...{'last': null, 'unread': 0, 'activity_at': 0},
    };
    final c = BridgedChat.fromJson({...rec.chat, if (clear) 'cleared': true});
    _emit(GatewayEvent('chat', chatId: chat, chat: c));
    return c;
  }

  /// What the person chose for a chat, as the node's chats carry it.
  Json _chosen(String chat) {
    final p = _prefs[chat];
    final pinned = p?['pinned'] == true;
    return {'pinned': pinned, 'pinned_at': pinned ? p!['pinned_at'] ?? 0 : 0, 'muted': p?['muted'] == true};
  }

  /// The room of agents the node linked to this chat, or why there is none yet.
  @visibleForTesting
  RoomLink agentRoom(String chat) {
    final l = _links[chat];
    if (l == null) {
      throw StateError(
        _d.roomSync != null
            ? Brand.say('This chat has no agents room yet. It is created the first time the list syncs with Decillion; try again in a moment.')
            : Brand.say('Agents need Decillion to link this chat to a room, and syncing is off.'),
      );
    }
    return l;
  }

  // ── the one thing the node learns ──
  void _scheduleSync() {
    if (_d.roomSync == null || _syncTimer != null) return;
    _syncTimer = Timer(_d.syncDelay, () {
      _syncTimer = null;
      unawaited(syncNow());
    });
  }

  Future<RoomSyncPlan?> syncNow() async {
    final sink = _d.roomSync;
    if (sink == null) return null;
    final plan = await planSync(
      [
        for (final r in _chats.values)
          SyncChat(
            id: '${r.chat['id']}',
            platform: '${r.chat['platform']}',
            kind: '${r.chat['kind']}',
            activityAt: (r.chat['activity_at'] as num?)?.toInt() ?? 0,
            title: '${r.chat['title'] ?? ''}',
          ),
      ],
      _sent,
      _deviceKey,
      _d.random,
    );
    if (plan.upsert.isEmpty && plan.remove.isEmpty) return plan;
    try {
      final rooms = await sink(plan.upsert, plan.remove);
      _sent = plan.known;
      for (final id in plan.remove) {
        _links.remove(id);
      }
      for (final r in rooms) {
        _links[r.id] = r;
      }
    } catch (_) {
      // Not sent, so it is planned again with the next change: local chats work without the node's list.
    }
    return plan;
  }

  void _emit(GatewayEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  /// Close every sandbox (sign-out of Decillion, or the app's own teardown). Accounts and sessions stay on the device.
  void stop() {
    _syncTimer?.cancel();
    _syncTimer = null;
    for (final l in [..._live.values, ..._logins.values]) {
      l.broker.dispose();
      l.rpc.close();
    }
    _live.clear();
    _logins.clear();
    _started = false;
  }
}

/// What a `via` plugin gets when the node's browser is not wired in: every request fails, in words.
class _NoNodeBrowser implements DeviceNet {
  const _NoNodeBrowser();
  @override
  Future<FetchResult> fetch(
    String url, {
    required String method,
    required Map<String, String> headers,
    Uint8List? body,
    required Duration timeout,
  }) => Future.error(StateError(Brand.say("This needs the Decillion node's browser, which is not available here.")));
  @override
  DeviceSocket openSocket(String url, List<String>? protocols) =>
      throw StateError(Brand.say("This needs the Decillion node's browser, which is not available here."));
}
