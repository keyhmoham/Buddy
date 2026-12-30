import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/platform_mode.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../data/services/federated_sign_in.dart';
import '../../../domain/models/auth_config.dart';

/// How people sign in to this node.
typedef SignInWays = ({AuthConfig config, bool google, bool googleReady, bool apple});

/// The ways this node and this device both have.
final signInWaysProvider = FutureProvider.autoDispose<SignInWays>((ref) async {
  final config = await ref.watch(tootiServiceProvider).authConfig();
  // One that this device cannot start must not take the others with it.
  Future<bool> works(bool offered, Future<bool> Function() start) async =>
      offered && await start().catchError((_) => false);
  return (
    config: config,
    google: config.google,
    googleReady: await works(config.google && config.googleClientId.isNotEmpty, () async {
      await FederatedSignIn.instance.initializeGoogle(config.googleClientId);
      return true;
    }),
    apple: await works(config.apple, FederatedSignIn.instance.appleAvailable),
  );
});

/// The names of the companies whose people sign in with their own account.
/// That is main Tooti's; a platform has its own accounts.
final companySignInProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  if (PlatformMode.active) return const [];
  try {
    final out = asJsonMap(
      await ref
          .watch(tootiServiceProvider)
          .invokeAction('enterprise', 'sso_discover', body: {'email': ''}, anonymous: true),
    );
    return [for (final p in asJsonMaps(out['providers'])) '${p['name']}'];
  } catch (_) {
    return const [];
  }
});
