import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, AssetManifest, rootBundle;

import '../../core/storage/secure_kv.dart';
import '../services/node_messenger_api.dart';
import 'broker.dart' show namespacedKv;
import 'device_net.dart';
import 'engine.dart';
import 'node_browser_net.dart';
import 'protocol.dart';
import 'relay_net.dart';
import 'room_sync.dart';
import 'runtime_source.dart';
import 'sandbox.dart';

/// Hex Ed25519 public keys that may sign a plugin delivered after the app was built (none: only the plugins inside the app run).
/// `--dart-define=LOCAL_PLUGIN_KEYS=key1,key2`.
const _trustedKeys = String.fromEnvironment('LOCAL_PLUGIN_KEYS');

/// `--dart-define=LOCAL_MESSENGERS=0` switches local mode off in a build; any other value (or none) leaves it on.
const localMessengersOn = String.fromEnvironment('LOCAL_MESSENGERS') != '0';

/// The plugins the app ships: `assets/plugins/<network>.{plugin.js,manifest.json}`, read from the app bundle.
Future<List<PluginBundle>> loadBundledPlugins([AssetBundle? bundle]) async {
  final b = bundle ?? rootBundle;
  final assets = (await AssetManifest.loadFromAssetBundle(b)).listAssets();
  final keys = assets.where((k) => k.startsWith('assets/plugins/') && k.endsWith('.manifest.json')).toList()..sort();
  // Read the bundles side by side; the order of [keys] is kept.
  return Future.wait([
    for (final key in keys)
      () async {
        final m = PluginManifest.fromJson(jsonDecode(await b.loadString(key)) as Map<String, dynamic>);
        final source = await b.loadString('assets/plugins/${m.id}.plugin.js');
        return PluginBundle(manifest: m, source: source, sha256: crypto.sha256.convert(utf8.encode(source)).toString());
      }(),
  ]);
}

/// Owns the on-device messenger engine for the signed-in person: starts it after sign-in (with a storage
/// namespace of that person's account, because sessions belong to the device, not to the account) and stops
/// every sandbox on sign-out. Accounts and their sessions stay in secure storage.
class LocalMessengerHub extends ChangeNotifier {
  LocalMessengerHub(
    this._node, {
    SecureKV? kv,
    DeviceNet? net,
    SandboxFactory? sandbox,
    Future<List<PluginBundle>> Function()? plugins,
    Future<Uint8List> Function(String)? assets,
  }) : _kv = kv,
       _net = net,
       _sandbox = sandbox,
       _plugins = plugins ?? loadBundledPlugins,
       _assets = assets;

  final NodeMessengerApi _node;
  final SecureKV? _kv;
  final DeviceNet? _net;
  final SandboxFactory? _sandbox;
  final Future<List<PluginBundle>> Function() _plugins;
  final Future<Uint8List> Function(String)? _assets;

  LocalMessengerEngine? _engine;
  String? _account;
  int _generation = 0;

  /// The running engine, or null (signed out, switched off, or this platform cannot run a plugin sandbox).
  LocalMessengerEngine? get engine => _engine;

  /// Whether this build and platform can run networks on the device.
  bool get supported => localMessengersOn && sandboxSupported;

  /// Starts the engine for [accountId], or stops it when null.
  Future<void> setAccount(String? accountId) async {
    if (accountId == _account) return;
    final g = ++_generation;
    _engine?.stop();
    _engine = null;
    _account = accountId;
    notifyListeners();
    if (accountId == null || !supported) return;
    // The web build cannot run a plugin whose manifest says `web: "no"` (it needs headers or cookies a page cannot send, and the node's relay is not enabled for it).
    final registry = [
      for (final b in await _plugins())
        if (!kIsWeb || b.manifest.web != 'no') b,
    ];
    if (registry.isEmpty || g != _generation) return;
    final net = _net ?? HttpDeviceNet();
    final engine = LocalMessengerEngine(
      EngineDeps(
        registry: registry,
        runtime: runtimeSource,
        assets: _assets ?? _loadAsset,
        sandbox: _sandbox ?? createSandbox,
        net: net,
        relayNet: kIsWeb ? RelayDeviceNet(net, _node.relayFetch) : null,
        nodeFetch: (via) => NodeBrowserNet(net, via, _node.browserFetch),
        nodeForget: _node.browserForget,
        kv: namespacedKv(
          _kv ?? createSecureKv(),
          'u${crypto.sha256.convert(utf8.encode(accountId)).toString().substring(0, 24)}',
        ),
        trustedKeys: [
          for (final k in _trustedKeys.split(','))
            if (k.trim().isNotEmpty) k.trim(),
        ],
        random: secureRandom,
        // The node learns room entries only. A node without these actions answers an error, and local chats work all the same.
        roomSync: (upsert, remove) async => [
          for (final r in await _node.localRoomsSync([for (final e in upsert) e.toJson()], remove))
            RoomLink.fromJson(r),
        ],
        roomLinks: () async => [for (final r in await _node.localRooms()) RoomLink.fromJson(r)],
      ),
    );
    await engine.start();
    if (g != _generation) {
      engine.stop();
      return;
    }
    _engine = engine;
    notifyListeners();
  }

  Future<Uint8List> _loadAsset(String name) async =>
      (await rootBundle.load('assets/plugins/$name')).buffer.asUint8List();

  @override
  void dispose() {
    _generation++;
    _engine?.stop();
    super.dispose();
  }
}
