import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../core/live/live_connection.dart';
import '../core/live/live_event.dart';
import '../core/live/live_reader.dart';
import '../core/network/node_config.dart';
import '../core/platform/platform_mode.dart';
import 'local_messenger/composite_messenger_api.dart';
import 'local_messenger/local_aware_agent_api.dart';
import 'local_messenger/local_messenger_hub.dart';
import 'messenger_plugins/plugin_host.dart';
import 'repositories/agent_overlay_repository.dart';
import 'repositories/messenger_repository.dart';
import 'services/bale_pay_gateway.dart';
import 'services/messenger_api.dart';
import 'services/node.dart';
import 'services/node_messenger_api.dart';
import 'services/session.dart';

export 'services/node.dart' show apiClientProvider, buddyServiceProvider;
export 'services/session.dart' show accountIdProvider, pushNotificationsProvider, sessionProvider;

// What the whole app is built on, each made once, when it is first needed.
// Anything else reads them with `ref`; nothing is handed from page to page.
// A test overrides the ones it plays (test/support/test_app.dart).

extension FollowsTheNode on Ref {
  /// Reads this provider again whenever the node says that [topics] changed;
  /// every [unheard] while the node announces nothing. Nothing is read while
  /// nobody looks at it, and many changes in a row are read together.
  void follow(
    Set<String> topics, {
    String space = '',
    String room = '',
    Duration unheard = const Duration(minutes: 1),
  }) {
    final since = Stopwatch()..start();
    Timer? soon;
    final heard = watch(liveProvider).listen(LiveInterest(topics, space: space, room: room), (_) {
      final early = _rest - since.elapsed;
      if (early <= Duration.zero) return invalidateSelf();
      soon ??= Timer(early, invalidateSelf);
    }, unheard: unheard);
    this
      ..onDispose(heard.cancel)
      ..onDispose(() => soon?.cancel());
  }

  /// The least time between two reads of what [follow] keeps.
  static const _rest = Duration(milliseconds: 500);

  /// Has a notifier's [read] keep its state as the node has it: now, and
  /// whenever something of [interest] changes. For a notifier that puts what
  /// it reads together with more; a plain list or record uses [follow].
  LiveReader keepRead(
    Future<void> Function() read,
    LiveInterest interest, {
    required Duration unheard,
    Duration rest = const Duration(milliseconds: 250),
  }) {
    final reader = LiveReader(watch(liveProvider), interest, read, unheard: unheard, rest: rest);
    onDispose(reader.close);
    unawaited(Future.microtask(reader.refresh));
    return reader;
  }

  /// Calls [onEvent] with every event of [interest] that carries the change
  /// itself, for as long as this provider lives.
  void hear(LiveInterest interest, void Function(LiveEvent event) onEvent) =>
      onDispose(watch(liveProvider).hear(interest, onEvent).cancel);
}

/// The line on which the node tells what changed: open while someone is
/// signed in and the app is on screen.
final liveProvider = Provider<LiveConnection>((ref) {
  final node = ref.watch(apiClientProvider);
  final live = LiveConnection(node.open);
  node.onUnreached = live.missed;
  final app = AppLifecycleListener(onHide: live.pause, onShow: live.resume);
  ref
    ..listen(accountIdProvider, fireImmediately: true, (_, account) {
      live.stop();
      if (account.isNotEmpty) live.start();
    })
    ..onDispose(() => node.onUnreached = null)
    ..onDispose(app.dispose)
    ..onDispose(live.dispose);
  return live;
});

/// The node's `messenger` actions. A node without them says so
/// (`messenger.status`) and the features do not appear.
final nodeMessengerApiProvider = Provider<NodeMessengerApi>(
  (ref) => NodeMessengerApi(ref.watch(apiClientProvider), ref.watch(liveProvider)),
);

/// The networks that run on this device (local mode), for the signed-in
/// person only; their sessions stay in this device's secure storage.
final localMessengerHubProvider = Provider<LocalMessengerHub>((ref) {
  final hub = LocalMessengerHub(ref.watch(nodeMessengerApiProvider));
  ref
    ..listen(accountIdProvider, fireImmediately: true, (_, account) {
      unawaited(hub.setAccount(account.isEmpty ? null : account).catchError((Object _) {}));
    })
    ..onDispose(hub.dispose);
  return hub;
});

/// The node's messengers and the device's in one; null in an app without them.
final messengerApiProvider = Provider<MessengerApi?>((ref) {
  final api = CompositeMessengerApi(ref.watch(nodeMessengerApiProvider), ref.watch(localMessengerHubProvider));
  ref.listen(accountIdProvider, (_, account) {
    if (account.isEmpty) api.reset();
  });
  return api;
});

/// The messenger plugins of the node (they draw messages and add composer
/// entries).
final messengerPluginsProvider = Provider<MessengerPluginHost?>((ref) {
  final api = ref.watch(messengerApiProvider);
  if (api == null) return null;
  final plugins = MessengerPluginHost(api);
  ref.onDispose(plugins.dispose);
  return plugins;
});

/// Every messenger's chats and messages. What it holds belongs to the account
/// that was signed in: a sign-out or another account starts it empty.
final messengersProvider = Provider<MessengerRepository?>((ref) {
  final api = ref.watch(messengerApiProvider);
  if (api == null) return null;
  final messengers = MessengerRepository(api);
  if (ref.watch(messengerPluginsProvider) case final plugins?) messengers.attachPlugins(plugins);
  ref
    ..listen(accountIdProvider, (_, _) => messengers.reset())
    ..onDispose(messengers.dispose);
  return messengers;
});

/// Asking agents from anywhere in the app; null in an app without them.
final agentApiProvider = Provider<AgentApi?>(
  (ref) => LocalAwareAgentApi(DecillionAgentApi(ref.watch(buddyServiceProvider)), ref.watch(nodeMessengerApiProvider)),
);

/// Credits through Bale: Buddy's own small gateway, null when this build
/// names none.
final balePayProvider = Provider<BalePayApi?>((ref) {
  final url = resolvePaymentsBaseUrl();
  if (url == null) return null;
  final client = ref.watch(apiClientProvider);
  final pay = BalePayGateway(baseUrl: url, session: () => client.session);
  ref.listen(accountIdProvider, (_, account) {
    if (account.isEmpty) pay.reset();
  });
  return pay;
});

/// Reading a provider where there is no `ref`: a function that is given the
/// page's context, such as one that opens a sheet. Widgets use their `ref`.
extension ReadProvider on BuildContext {
  T read<T>(ProviderListenable<T> provider) => ProviderScope.containerOf(this, listen: false).read(provider);
}

/// The platform this client was made for: its name and its frontend
/// (`PlatformMode`).
final platformInfoProvider = FutureProvider.autoDispose<PlatformInfo>(
  (ref) => ref.watch(buddyServiceProvider).platformInfo(),
);
