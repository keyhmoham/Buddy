import '../../design/widgets/panel_page.dart';
import '../../domain/models/bot.dart';
import '../../features/computer/presentation/computer_view.dart';
import '../../features/computer/presentation/preview_view.dart';
import '../../features/conversation/presentation/widgets/room_work_view.dart';
import '../../features/files/presentation/file_viewer.dart';
import '../../features/gadgets/presentation/gadgets_panel.dart';
import '../../features/routines/presentation/routines_panel.dart';
import '../../features/tools/presentation/connect/add_app.dart';
import '../../features/workspace/presentation/workspace_entry.dart' as workspace;
import '../../shared/navigation/app_paths.dart';
import 'over_page.dart';

/// What belongs to a space or to one of its rooms and opens over whatever
/// shows it: a room of a space, a direct chat, a chat of a messenger.
List<OverPage> spacePages() => [
  OverPage(
    'rooms/:id/work',
    (at) => RoomWorkPanel(
      place: (space: at['space'], room: at['id']),
      host: at.known is RoomWorkHost ? at.known! as RoomWorkHost : const RoomWorkHost(),
    ),
    width: 520,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closeWork,
  ),
  ...tabbed(
    'rooms/:id/routines',
    (at) => RoutinesPanel(
      spaceId: at['space'],
      roomId: at['id'],
      tab: at['tab'],
      onTab: (tab) => at.move(AppPaths.roomRoutines(at['id'], space: at['space'], tab: tab)),
      host: at.known is RoutinesHost ? at.known! as RoutinesHost : (room: '', onHide: null),
    ),
    width: 760,
    narrow: NarrowPanel.sheet,
  ),
  OverPage(
    'spaces/:id/computer',
    (at) => ComputerPanel(spaceId: at['id'], onClose: at.close),
    width: 960,
    narrow: NarrowPanel.screen,
  ),
  OverPage(
    'spaces/:id/computer/full',
    (at) => ComputerPanel(spaceId: at['id'], onClose: at.close, fullScreen: true),
    shape: OverShape.window,
  ),
  OverPage(
    'spaces/:id/files/:path(.+)',
    (at) => WorkspaceFileViewer(spaceId: at['id'], path: '/${at['path']}', onClose: at.close),
    width: 760,
    narrow: NarrowPanel.sheet,
  ),
  for (final path in const ['spaces/:id/previews/:page(.+)', 'previews/:page(.+)'])
    OverPage(
      path,
      (at) => PreviewPanel(
        spaceId: at['id'],
        page: AppPaths.previewed(at['page']),
        title: at.known is String ? at.known! as String : '',
        onClose: at.close,
      ),
      width: 960,
      narrow: NarrowPanel.screen,
    ),
  for (final path in const ['spaces/:id/apps/:bot', 'apps/:bot/run'])
    OverPage(
      path,
      (at) => workspace.appPage(at['bot'], spaceId: at['id'], known: at.known is Bot ? at.known! as Bot : null),
      shape: OverShape.window,
    ),
  ...tabbed(
    'spaces/:id/add-app',
    (at) => AddAppSheet(
      spaceId: at['id'],
      filter: at['tab'],
      onFilter: (filter) => at.move(AppPaths.addApp(at['id'], filter: filter)),
    ),
    shape: OverShape.form,
  ),
  OverPage(
    'spaces/:id/feed',
    (at) => workspace.spaceFeedPage(at['id']),
    width: 760,
    narrow: NarrowPanel.sheet,
    closeLabel: (l) => l.closeSpaceFeed,
  ),
  OverPage('gadgets/:id', (at) => GadgetPage(id: at['id'], known: at.known, spaceId: at['space'], roomId: at['room'])),
];
