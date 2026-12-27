import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

/// What the person typed and did not send, by chat, until the app closes or
/// they sign out.
final draftsProvider = Provider<Map<String, String>>((ref) {
  ref.watch(accountIdProvider);
  return {};
});
