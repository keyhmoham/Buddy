import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/messenger.dart';
import '../providers.dart';
import 'messenger_repository.dart';
import 'read_marks.dart';

/// Every messenger's chats and messages. What it holds belongs to the account
/// that was signed in: a sign-out or another account starts it empty.
final messengersProvider = Provider<MessengerRepository?>((ref) {
  final api = ref.watch(messengerApiProvider);
  if (api == null) return null;
  final messengers = MessengerRepository(api, onRead: (marks) => ref.read(readMarksProvider.notifier).reach(marks));
  if (ref.watch(messengerPluginsProvider) case final plugins?) messengers.attachPlugins(plugins);
  ref
    ..listen(accountIdProvider, (_, _) => messengers.reset())
    ..onDispose(messengers.dispose);
  return messengers;
});

/// A chat of a connected messenger by its id; null when the person has none.
final messengerChatProvider = FutureProvider.autoDispose.family<BridgedChat?, String>((ref, id) async {
  ref.watch(accountIdProvider);
  return ref.watch(messengersProvider)?.find(id);
});
