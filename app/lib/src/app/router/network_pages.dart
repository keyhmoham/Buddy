import '../../design/widgets/panel_page.dart';
import '../../features/messengers/presentation/found/found_comments.dart';
import '../../features/messengers/presentation/found/found_page.dart';
import '../../features/messengers/presentation/found/network_places.dart';
import '../../shared/navigation/app_paths.dart';
import 'over_page.dart';

/// What the networks of the person show besides their chats.
List<OverPage> networkPages() => [
  OverPage(
    'found/:network/posts/:id/comments',
    (at) => FoundPlace(
      network: at['network'],
      kind: 'posts',
      id: at['id'],
      login: at['as'],
      known: at.known,
      builder: (found, actions) => PostTalkView(post: found, actions: actions),
    ),
    width: 440,
    narrow: NarrowPanel.sheet,
  ),
  ...tabbed(
    'found/:network/:kind/:id',
    (at) => FoundPlace(
      network: at['network'],
      kind: at['kind'],
      id: at['id'],
      login: at['as'],
      known: at.known,
      builder: (found, actions) => foundPage(
        found,
        actions,
        tab: at['tab'],
        onTab: (tab) => at.move(AppPaths.found(at['network'], at['kind'], at['id'], tab: tab, login: at['as'])),
      ),
    ),
  ),
  for (final path in const ['reels', 'reels/:network/:id'])
    OverPage(
      path,
      (at) => ReelsPlace(network: at['network'], id: at['id'], login: at['as'], known: at.known, onMove: at.move),
      shape: OverShape.viewer,
    ),
  OverPage(
    'stories/:network/:id',
    (at) => StoriesPlace(network: at['network'], id: at['id'], login: at['as'], known: at.known, onMove: at.move),
    shape: OverShape.glass,
  ),
];
