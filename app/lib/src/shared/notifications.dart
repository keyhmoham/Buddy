import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/live/live_event.dart';
import '../core/live/live_reader.dart';
import '../data/providers.dart';
import '../domain/models/app_notification.dart';
import '../domain/models/invitation.dart';

/// How many notifications the person has not seen.
final unreadNotificationsProvider = NotifierProvider.autoDispose<UnreadNotifications, int>(UnreadNotifications.new);

class UnreadNotifications extends Notifier<int> {
  @override
  int build() {
    ref.watch(accountIdProvider);
    final reader = LiveReader(
      ref.watch(liveProvider),
      const LiveInterest({'notifications'}),
      _read,
      unheard: const Duration(seconds: 10),
    );
    ref.onDispose(reader.close);
    unawaited(Future.microtask(reader.refresh));
    return 0;
  }

  Future<void> _read() async {
    try {
      final unread = (await ref.read(buddyServiceProvider).fetchNotifications(limit: 1)).unread;
      if (ref.mounted) state = unread;
    } catch (_) {
      // The number stays until the next change.
    }
  }

  /// The person looks at them.
  void clear() => state = 0;
}

/// The latest notifications as they are when the list opens. Reading them
/// marks them seen on the node; the marks stay for this look.
final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final service = ref.watch(buddyServiceProvider);
  final page = await service.fetchNotifications();
  if (page.unread > 0) unawaited(service.markNotificationsRead().then((_) {}, onError: (_) {}));
  return page.items;
});

/// The spaces the person is asked into.
final invitationsProvider = AsyncNotifierProvider.autoDispose<Invitations, List<Invitation>>(Invitations.new);

class Invitations extends AsyncNotifier<List<Invitation>> {
  @override
  Future<List<Invitation>> build() {
    ref.watch(accountIdProvider);
    final heard = ref.watch(liveProvider).listen(const LiveInterest({'invitations'}), (_) => ref.invalidateSelf());
    ref.onDispose(heard.cancel);
    return ref.watch(buddyServiceProvider).fetchInvitations();
  }

  /// Goes into the space, or not. The invitation is gone either way.
  Future<void> answer(Invitation invitation, {required bool accept}) async {
    await ref.read(buddyServiceProvider).answerInvitation(invitation.id, accept: accept);
    ref.invalidateSelf();
  }
}
