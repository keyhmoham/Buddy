import 'tooti/accounts_api.dart';
import 'tooti/admin_api.dart';
import 'tooti/agents_api.dart';
import 'tooti/auth_api.dart';
import 'tooti/computer_api.dart';
import 'tooti/desk_api.dart';
import 'tooti/files_api.dart';
import 'tooti/market_api.dart';
import 'tooti/messages_api.dart';
import 'tooti/posts_api.dart';
import 'tooti/routines_api.dart';
import 'tooti/spaces_api.dart';
import 'tooti/tools_api.dart';
import 'tooti/tooti_api.dart';
import 'tooti/voice_api.dart';

export '../../domain/models/theme_pack_remote.dart';

/// Everything Tooti asks of the node, one mixin for each area.
class TootiService extends TootiApi
    with
        AuthApi,
        SpacesApi,
        AccountsApi,
        FilesApi,
        MessagesApi,
        AgentsApi,
        ToolsApi,
        DeskApi,
        ComputerApi,
        PostsApi,
        MarketApi,
        RoutinesApi,
        VoiceApi,
        AdminApi {
  TootiService(super.client);
}
