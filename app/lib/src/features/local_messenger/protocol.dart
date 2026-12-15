import 'dart:async';
import 'dart:typed_data';

/// Local messenger mode: each network's client logic is a **plugin**, one JavaScript file that
/// runs inside a hidden, sandboxed web view (a headless web view on a phone, an `<iframe sandbox>`
/// on the web). The plugin has no network, no storage and no DOM of its own: it talks to the app
/// only through a small RPC, and the app (the *host*) grants what its manifest declares.
///
/// Nothing here goes through the Decillion node: a plugin's traffic goes from the device to the
/// network, and its session is kept in the device's secure storage. A port of the Expo client's
/// `localMessenger/protocol.ts`; the plugin files and the sandbox runtime are the same files.

Object? _pick(Map<String, dynamic> j, String k) => j[k];

/// What a plugin says about itself. `net` is the only place it may connect to: exact hosts, or `*.suffix`.
class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.network,
    required this.name,
    required this.version,
    required this.net,
    this.dynamicHosts = false,
    this.flows = const [],
    this.caps = const {},
    this.license = '',
    this.upstream = '',
    this.wasm,
    this.web = 'no',
    this.via,
    this.raw = const {},
  });

  final String id;
  final String network;
  final String name;
  final String version;

  /// Hosts the plugin may reach over https / wss. A request to any other host is refused by the host, not by the plugin.
  final List<String> net;

  /// The person types the server (a Zulip organisation, an IRC gateway): the plugin may ask to allow that one origin.
  final bool dynamicHosts;

  /// The login flows, as the node's platform list gives them (`id`, `name`, `description`).
  final List<Map<String, dynamic>> flows;

  /// What a chat of this network accepts, in the node's `caps` JSON shape.
  final Map<String, dynamic> caps;
  final String license;
  final String upstream;

  /// A core compiled to WebAssembly: the asset's name, its SHA-256 and its size.
  final PluginWasm? wasm;

  /// `yes`, `if-cors`, `relay` or `no`: does it work in the web build.
  final String web;

  /// The plugin's requests are made by a browser the node keeps signed in for the person (`browser_fetch`), because the site answers only
  /// a real browser. `site` is the node's own name for the site; `cookie` the session cookie the plugin sends, which the node moves into
  /// its browser's profile. The node sees the requests and keeps the session until the account is disconnected.
  final PluginVia? via;

  /// The manifest as read (the signature covers it).
  final Map<String, dynamic> raw;

  factory PluginManifest.fromJson(Map<String, dynamic> j) {
    final w = _pick(j, 'wasm');
    return PluginManifest(
      id: '${j['id']}',
      network: '${j['network']}',
      name: '${j['name']}',
      version: '${j['version'] ?? ''}',
      net: [for (final h in (j['net'] as List? ?? const [])) '$h'],
      dynamicHosts: j['dynamicHosts'] == true,
      flows: [for (final f in (j['flows'] as List? ?? const [])) if (f is Map) f.cast<String, dynamic>()],
      caps: (j['caps'] as Map?)?.cast<String, dynamic>() ?? const {},
      license: '${j['license'] ?? ''}',
      upstream: '${j['upstream'] ?? ''}',
      wasm: w is Map ? PluginWasm('${w['asset']}', '${w['sha256']}', (w['bytes'] as num).toInt()) : null,
      web: '${j['web'] ?? 'no'}',
      via: j['via'] is Map ? PluginVia('${(j['via'] as Map)['site']}', '${(j['via'] as Map)['cookie']}') : null,
      raw: j,
    );
  }
}

class PluginVia {
  const PluginVia(this.site, this.cookie);
  final String site;
  final String cookie;
}

class PluginWasm {
  const PluginWasm(this.asset, this.sha256, this.bytes);
  final String asset;
  final String sha256;
  final int bytes;
}

/// A plugin as the app holds it: its manifest, the exact source that runs, and the proof of where it came from.
class PluginBundle {
  const PluginBundle({required this.manifest, required this.source, required this.sha256, this.signature, this.bundled = true});
  final PluginManifest manifest;
  final String source;

  /// Hex SHA-256 of [source].
  final String sha256;

  /// Hex Ed25519 signature over the bundle digest; required for a plugin not shipped in the app binary.
  final String? signature;
  final bool bundled;
}

/// The one pipe between the host and a sandbox. Only strings pass (a web view cannot carry more).
abstract class Transport {
  void post(String message);
  void onMessage(void Function(String message) listener);

  /// The sandbox died without being asked to (the OS reclaimed its web view process): the engine starts it again.
  void onDead(void Function() listener) {}
  void close();
}

/// Starts a sandbox that loads [html] and returns the pipe to it.
typedef SandboxFactory = Transport Function(String html);

/// What a plugin asks the host: a `fetch`, a socket, its storage.
class FetchResult {
  const FetchResult(this.status, this.statusText, this.headers, this.body);
  final int status;
  final String statusText;
  final Map<String, String> headers;
  final Uint8List body;
}

/// The device's own network, injected so the broker is the same on every platform and testable without one.
abstract class DeviceNet {
  Future<FetchResult> fetch(String url, {required String method, required Map<String, String> headers, Uint8List? body, required Duration timeout});
  DeviceSocket openSocket(String url, List<String>? protocols);
}

/// One WebSocket. Events arrive through the callbacks.
abstract class DeviceSocket {
  void send(Object data); // String or Uint8List
  void close();
  void listen({required void Function() onOpen, required void Function(Object data) onMessage, required void Function(int? code) onClose, required void Function() onError});
}

/// Where a plugin's secrets live (secure storage), namespaced by the broker.
abstract class SecureKV {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
  Future<void> del(String key);
}

typedef Json = Map<String, dynamic>;
