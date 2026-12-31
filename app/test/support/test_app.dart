import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/app/app.dart';
import 'package:tooti/src/core/live/live_connection.dart';
import 'package:tooti/src/core/network/session_store.dart';
import 'package:tooti/src/data/providers.dart';
import 'package:tooti/src/data/repositories/agent_overlay_repository.dart';
import 'package:tooti/src/data/repositories/messenger_repository.dart';
import 'package:tooti/src/data/repositories/messengers.dart';
import 'package:tooti/src/data/services/messenger_api.dart';
import 'package:tooti/src/data/services/session.dart';
import 'package:tooti/src/data/services/tooti_service.dart';

/// The app's providers in a test: [service] plays the node, and there are no
/// messengers unless some are given. It ends with the test.
class TestApp {
  TestApp(
    this.service, {
    MessengerApi? messengerApi,
    MessengerRepository? messengers,
    AgentApi? agents,
    List<Override> overrides = const [],
  }) {
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tootiServiceProvider.overrideWithValue(service),
        liveProvider.overrideWithValue(live),
        sessionProvider.overrideWith(_Session.new),
        messengerApiProvider.overrideWithValue(messengerApi ?? messengers?.api),
        messengersProvider.overrideWithValue(messengers),
        messengerPluginsProvider.overrideWithValue(null),
        agentApiProvider.overrideWithValue(agents),
        balePayProvider.overrideWithValue(null),
        ...overrides,
      ],
    );
    // The session kept on the device is looked for at once, as in the app.
    read(sessionProvider);
    addTearDown(container.dispose);
  }

  final TootiService service;

  /// Never connects: a test plays the node with `live.deliver`.
  final live = LiveConnection.still();
  late final ProviderContainer container;

  MessengerRepository? get messengers => read(messengersProvider);

  T read<T>(ProviderListenable<T> provider) => container.read(provider);

  /// Someone is signed in.
  void signIn([Session session = someone]) => (read(sessionProvider.notifier) as _Session).put(session);

  void signOut() => (read(sessionProvider.notifier) as _Session).drop();

  static const someone = Session(accountId: 'me', handle: 'test', token: 'x', privateKey: '', publicKey: '');

  /// [child] with these providers above it.
  Widget wrap(Widget child) => _Providers(key: ObjectKey(container), container: container, child: child);

  /// The whole app.
  Widget get app => wrap(const TootiApp());
}

/// Ends the providers with the widgets: what a page followed stops at once, as
/// a test must not leave a timer behind.
class _Providers extends StatefulWidget {
  const _Providers({super.key, required this.container, required this.child});

  final ProviderContainer container;
  final Widget child;

  @override
  State<_Providers> createState() => _ProvidersState();
}

class _ProvidersState extends State<_Providers> {
  @override
  void dispose() {
    super.dispose();
    widget.container.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(container: widget.container, child: widget.child);
}

class _Session extends SessionNotifier {
  void drop() => state = const SessionState(ready: true);

  void put(Session session) {
    state = state.copyWith(session: session);
    refreshRole();
  }
}
