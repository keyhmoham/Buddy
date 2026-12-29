part of '../messenger_panel.dart';

/// Repository events arrive in bursts (a sync lands hundreds of chat events): the first redraws
/// at once, the rest are folded into one redraw per [_repoWindow].
const _repoWindow = Duration(milliseconds: 150);

/// Loading.
mixin _ChatListLoading on _ChatListBase {
  @override
  ChatSummary _summaryOf(BridgedChat c) =>
      _summaries[c] ??= summaryOfBridged(c, imageUrl: ref.read(messengerApiProvider)?.mediaUrl(c.avatar) ?? '');

  /// What the list reads from the messenger repository. A typing dot or a message of an open chat
  /// changes nothing here, so such events no longer rebuild the list.
  int _repoSig() {
    final repo = ref.read(messengersProvider);
    if (repo == null) return 0;
    return Object.hash(
      identityHashCode(repo.chats),
      repo.available,
      repo.hasAccounts,
      repo.anySyncing,
      Object.hashAllUnordered(repo.connectedIds),
      Object.hashAll([for (final e in repo.syncState.entries) Object.hash(e.key, e.value.chats, e.value.syncing)]),
    );
  }

  void _messengersChanged() {
    if (!mounted) return;
    if (_repoTimer != null) {
      _repoDirty = true;
      return;
    }
    final sig = _repoSig();
    if (sig == _lastRepoSig) return;
    _lastRepoSig = sig;
    setState(() {});
    _repoTimer = Timer(_repoWindow, () {
      _repoTimer = null;
      if (_repoDirty && mounted) {
        _repoDirty = false;
        _messengersChanged();
      }
    });
  }

  void _searchChanged() {
    _queryTimer?.cancel();
    _queryTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      final next = _search.text.trim().toLowerCase();
      if (next != _query) setState(() => _query = next);
    });
    // The clear button follows every keystroke; the list itself waits.
    setState(() {});
  }

  /// Reads both lists again (a pull on the list).
  Future<void> _refresh() async {
    unawaited(ref.read(messengersProvider)?.refreshChats());
    unawaited(ref.read(placeProvider(Places.stories).notifier).refresh());
    await _does.refresh();
  }
}
