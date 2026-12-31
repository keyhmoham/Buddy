import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../data/found_reads.dart';
import '../found/found_actions.dart';
import '../found/found_deeds.dart';
import '../stories/profile_stories.dart';

/// Someone a network shows whom the person may have no chat with: what [foundPageProvider] reads of them, with what was
/// done to them and their posts since.
class FoundProfileModel extends ProfileModel {
  FoundProfileModel(ProviderContainer reads, this.actions, this.found, {String tab = ''})
    : _place = foundPageProvider((finder: actions.search.finder, found: found)) {
    _state = reads.listen(_place, (_, _) => notifyListeners());
    _reader = reads.read(_place.notifier)..start(tab);
    deeds.addListener(notifyListeners);
  }

  final FoundActions actions;

  /// What was tapped: shown at once, while the rest is asked for.
  final FoundAt found;

  final NotifierProvider<FoundPageReader, FoundPageState> _place;
  late final ProviderSubscription<FoundPageState> _state;
  late final FoundPageReader _reader;
  bool _asked = false;

  FoundDeeds get deeds => actions.search.deeds;
  FoundPageState get state => _state.read();
  FoundPage? get page => state.page;

  /// The page's own words about them, else what the answer that led here said.
  FoundAt get about => FoundAt(found.source, page?.about ?? found.hit);

  @override
  bool get ready => page != null || found.hit.title.isNotEmpty;

  @override
  String get error => ready ? '' : state.error;

  @override
  Future<void> read() async {
    // The provider asks by itself the first time.
    if (!_asked) {
      _asked = true;
      return;
    }
    await (page == null ? retry() : _reader.refresh());
  }

  Future<void> retry() => _reader.retry();
  void show(String tab) => _reader.show(tab);
  void replied(Found to, Found mine) => _reader.replied(to, mine);

  void more() {
    final l = state.list;
    if (l.asked && !l.loading && l.next.isNotEmpty && l.error.isEmpty) _reader.more();
  }

  ProfileStories get stories => ProfileStories(found.source, page?.stories ?? const []);

  @override
  void dispose() {
    deeds.removeListener(notifyListeners);
    _state.close();
    super.dispose();
  }
}
