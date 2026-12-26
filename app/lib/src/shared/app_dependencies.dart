import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/cache/cache_backend.dart';
import '../core/cache/platform_backend.dart';
import '../core/cache/read_cache.dart';
import '../core/network/api_client.dart';
import '../data/services/bale_pay_gateway.dart';
import '../data/services/messenger_api.dart';
import '../data/services/node_messenger_api.dart';
import '../data/services/session_controller.dart';
import '../data/repositories/agent_overlay_repository.dart';
import '../data/repositories/market_repository.dart';
import '../data/repositories/messenger_repository.dart';
import '../data/repositories/room_repository.dart';
import '../data/services/buddy_service.dart';
import '../features/messengers/plugins/plugin_host.dart';
import '../data/local_messenger/composite_messenger_api.dart';
import '../data/local_messenger/local_aware_agent_api.dart';
import '../data/local_messenger/local_messenger_hub.dart';
import 'pet/decillion_look.dart';
import 'widgets/avatar.dart';

/// Base URL of the Decillion node the app is a client of. Override at build time with
/// `--dart-define=API_BASE_URL=...` (web/mobile) or edit here. The special
/// value `same-origin` makes a web build call the server it is served from
/// (the docker compose setup serves the app and proxies the API on one origin).
const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8080',
);

/// Where Buddy's payments gateway (`gateway/`, `/_buddy/v1`) lives, for Bale
/// (`--dart-define=PAYMENTS_BASE_URL=https://...`). Left empty (or `same-origin`) a web build looks for it
/// on the page's own origin, where Buddy's container proxies `/_buddy/` to it, and a native build has none
/// (give it the gateway's URL). `off` turns Bale payments off for the build. Wherever the gateway is not
/// answering the wallet simply does not offer them. (Messengers are not here: they are the Decillion
/// node's own `messenger` actions, called through the same signed client as everything else.)
const String kPaymentsBaseUrl = String.fromEnvironment('PAYMENTS_BASE_URL');

/// The effective API base URL (resolves `same-origin` on the web).
String resolveApiBaseUrl() {
  if (kApiBaseUrl == 'same-origin' || kApiBaseUrl.isEmpty) {
    return kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8080';
  }
  return kApiBaseUrl;
}

/// The payments gateway's base URL: [kPaymentsBaseUrl] when it is a URL; the page's own origin on the web
/// when it is empty or `same-origin`; null (no Bale payments) on a native build without a URL, or for `off`.
String? resolvePaymentsBaseUrl({String configured = kPaymentsBaseUrl}) {
  final raw = configured.trim();
  if (raw == 'off' || raw == 'none') return null;
  if (raw.isEmpty || raw == 'same-origin') return kIsWeb ? Uri.base.origin : null;
  return raw.replaceAll(RegExp(r'/+$'), '');
}

/// App-level composition root. Provides the signed API client, the server
/// service and the repositories consumed by the UI.
class AppDependencies {
  AppDependencies({
    required this.sessionController,
    required this.service,
    required this.marketRepository,
    required this.roomRepository,
    this.messengerApi,
    this.balePay,
    this.messengers,
    this.agentApi,
    this.messengerPlugins,
  }) {
    // Avatars anywhere in the app show their pictures through this service.
    Avatars.resolve = service.avatarImage;
    DecillionLook.fetch = service.fetchDmAssistant;
  }

  factory AppDependencies.create({String? baseUrl, String? paymentsBaseUrl}) {
    // Reads are kept per account in an encrypted offline cache (core/cache): chats, rooms, spaces, histories, files.
    final client = BuddyApiClient(baseUrl: baseUrl ?? resolveApiBaseUrl(), cache: ReadCache(LazyCacheBackend(createPlatformBackend)));
    final service = BuddyService(client);
    final sessionController = SessionController(service);
    // Messengers are the Decillion node's `messenger` actions, called with the same signed client as
    // everything else. A node without them says so (`messenger.status`) and the features do not appear.
    final nodeMessengers = NodeMessengerApi(client);
    // The networks that run on this device (local mode) join the node's in one chat list; see local_messenger/.
    final localMessengers = LocalMessengerHub(nodeMessengers);
    final messengerApi = CompositeMessengerApi(nodeMessengers, localMessengers);
    // Selling credits through Bale is Buddy's own small gateway, only when this build names one.
    final payUrl = paymentsBaseUrl ?? resolvePaymentsBaseUrl();
    final balePay = payUrl == null ? null : BalePayGateway(baseUrl: payUrl, session: () => client.session);
    // A messenger's chats are read into the Chats tab once the node says which plugins draw it.
    final plugins = MessengerPluginHost(messengerApi);
    final messengers = MessengerRepository(messengerApi)..attachPlugins(plugins);
    String? shownAccount = sessionController.session?.accountId;
    sessionController.addListener(() {
      // What the repository holds in memory belongs to the account that was signed in: a sign-out or another
      // account starts it empty.
      final now = sessionController.isLoggedIn ? sessionController.session?.accountId : null;
      if (now != shownAccount) {
        shownAccount = now;
        messengers.reset();
      }
      if (!sessionController.isLoggedIn) {
        messengerApi.reset();
        balePay?.reset();
      }
      // The on-device messengers run for the signed-in person only; their sessions stay in this device's secure storage.
      unawaited(localMessengers.setAccount(sessionController.isLoggedIn ? sessionController.session?.accountId : null).catchError((Object _) {}));
    });
    return AppDependencies(
      sessionController: sessionController,
      service: service,
      marketRepository: MarketRepository(service),
      roomRepository: RoomRepository(service),
      messengerApi: messengerApi,
      balePay: balePay,
      messengers: messengers,
      agentApi: LocalAwareAgentApi(DecillionAgentApi(service), nodeMessengers),
      messengerPlugins: plugins,
    );
  }

  /// Wiring with a pre-built service (used by tests with a fake service).
  factory AppDependencies.withService(BuddyService service) {
    final sessionController = SessionController(service);
    return AppDependencies(
      sessionController: sessionController,
      service: service,
      marketRepository: MarketRepository(service),
      roomRepository: RoomRepository(service),
    );
  }

  final SessionController sessionController;
  final BuddyService service;
  final MarketRepository marketRepository;
  final RoomRepository roomRepository;

  /// The node's messenger features and what is built on them; null where there are none
  /// (tests, or a build that does not include messengers).
  final MessengerApi? messengerApi;

  /// Credits through Bale; null where this build has no payments gateway.
  final BalePayApi? balePay;
  final MessengerRepository? messengers;
  final AgentApi? agentApi;

  /// The messenger plugins of the node (they draw messages and add composer entries).
  final MessengerPluginHost? messengerPlugins;
}
