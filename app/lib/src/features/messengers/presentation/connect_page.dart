import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/repositories/messengers.dart';
import '../../../design/theme/style_context.dart';
import '../../../domain/models/messenger_login.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import 'login_flow_sheet.dart';

/// Connects an account of [platform], on its page over this one. Whether one
/// was connected.
Future<bool> connectMessenger(BuildContext context, MessengerPlatform platform, {bool local = false}) async =>
    await AppRoutes.current.open(context, AppPaths.connect(platform.id, onDevice: local), known: platform) == true;

/// The networks as the node last told them, once they were asked for.
final _platformsProvider = FutureProvider.autoDispose<MessengerRepository?>((ref) async {
  final repo = ref.watch(messengersProvider);
  if (repo == null) return null;
  if (repo.available != true) await repo.init();
  if (repo.available == true && repo.platforms.isEmpty) await repo.refreshPlatforms();
  return repo;
});

/// The way to connect an account of the network [id], at its address.
/// [local]: its client runs on this device.
class ConnectPage extends ConsumerWidget {
  const ConnectPage({super.key, required this.id, this.local = false, this.known});

  final String id;
  final bool local;

  /// The network, when it was opened from a list of them.
  final Object? known;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(messengersProvider), read = ref.watch(_platformsProvider);
    final platform = known is MessengerPlatform
        ? known! as MessengerPlatform
        : (local ? repo?.devicePlatforms : repo?.platforms)?.where((p) => p.id == id && p.flows.isNotEmpty).firstOrNull;
    if (repo != null && platform != null) {
      return LoginFlowSheet(
        api: repo.api,
        platform: platform,
        local: local,
        onConnected: () => unawaited(repo.refreshPlatforms().then((_) => repo.refreshChats())),
      );
    }
    return Padding(
      padding: context.insets(const EdgeInsets.all(32)),
      child: Center(
        heightFactor: 1,
        child: read.isLoading
            ? const CircularProgressIndicator(strokeWidth: 2)
            : Text(context.l10n.noMessengerIsTurnedOnOn, textAlign: TextAlign.center),
      ),
    );
  }
}
