import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/gateway_exception.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_message.dart';
import '../repositories/messenger_repository.dart';
import '../services/messenger_api.dart';
import 'plugin_contract.dart';

/// The messenger plugins, as the app sees them.
///
/// A plugin draws what one network adds to a message (a WhatsApp business label, a Telegram dice, a
/// Discord link preview, a poll) and is code of the Decillion node, run there in a sandbox with a time
/// budget. The app runs none of it: each message arrives with what the plugins drew (`plugin`), a tap on
/// something they drew is asked of the node (`plugin_action`), and the attach menu's extra entries come
/// from it too (`composer`). Everything a plugin returns is untrusted input: it is drawn only as the app's
/// own widgets and acted on only through the short list of actions in `plugin_contract.dart`. A message
/// no plugin drew anything for is drawn by the app's own renderer, which every message has anyway.
class MessengerPluginHost extends ChangeNotifier implements ChatSyncPlugins {
  MessengerPluginHost(this.api);

  final MessengerApi api;
  final Map<String, PluginInfo> _offered = {};
  Future<void>? _loading;
  bool _disposed = false;

  @override
  Listenable get changes => this;

  /// Whether a plugin of the node draws messages of [network] (the generic one draws every network's).
  @override
  bool loadedFor(String network) => _offered.values.any((p) => p.drawsFor(network));

  /// Plugin ids the node runs, for tests and diagnostics.
  Iterable<String> get loadedIds => _offered.keys;

  /// Learns which plugins the node runs, once. Safe to call from every screen.
  @override
  Future<void> ensureLoaded() => _loading ??= _load();

  /// Asks again (after a sign-in, or a server change).
  Future<void> reload() async {
    _offered.clear();
    _loading = null;
    await ensureLoaded();
  }

  Future<void> _load() async {
    final List<PluginInfo> offered;
    try {
      offered = await api.plugins();
    } catch (_) {
      // Not signed in yet, or a node without messengers: every message is drawn by the app, and
      // the next screen to ask tries again.
      _loading = null;
      return;
    }
    for (final info in offered) {
      _offered[info.id] = info;
    }
    if (!_disposed) notifyListeners();
  }

  // What was read of each message (a message is replaced, never changed, so its object is the key).
  final Expando<PluginSlots> _slots = Expando('plugin slots');
  final Expando<bool> _read = Expando('plugin slots read');

  /// What the node's plugins drew for [m], without waiting. Null when nothing was drawn.
  PluginSlots? peek(BridgedMessage m, BridgedChat chat) {
    if (_read[m] != true) {
      _slots[m] = PluginSlots.parse(m.plugin);
      _read[m] = true;
    }
    return _slots[m];
  }

  /// A message always carries what was drawn for it.
  bool known(BridgedMessage m, BridgedChat chat) => true;

  Future<PluginSlots?> render(BridgedMessage m, BridgedChat chat) async => peek(m, chat);

  /// Nothing is drawn ahead of the screen: it arrives with the messages.
  Future<void> prefetch(Iterable<BridgedMessage> messages, BridgedChat chat) async {}

  /// What a plugin does when a person taps something it drew. The node only answers actions the
  /// plugin's manifest asked the capability for; the app still drops anything outside its own list.
  Future<List<PluginAction>> act(String handler, Map<String, dynamic> data, BridgedMessage m, BridgedChat chat) async {
    try {
      return parseActions(await api.pluginAction(chat.id, m.id, handler, data));
    } on GatewayException {
      // A tap that cannot be answered (the message is no longer loaded, the node is away) does nothing.
      return const [];
    }
  }

  /// The entries the plugins add to the attach menu of [chat].
  Future<List<ComposerEntry>> composerEntries(BridgedChat chat) async {
    try {
      return parseComposerEntries(await api.composerEntries(chat.id));
    } on GatewayException {
      return const [];
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _offered.clear();
    super.dispose();
  }
}
