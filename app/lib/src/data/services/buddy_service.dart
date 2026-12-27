import 'buddy/accounts_api.dart';
import 'buddy/admin_api.dart';
import 'buddy/agents_api.dart';
import 'buddy/auth_api.dart';
import 'buddy/buddy_api.dart';
import 'buddy/computer_api.dart';
import 'buddy/desk_api.dart';
import 'buddy/files_api.dart';
import 'buddy/market_api.dart';
import 'buddy/messages_api.dart';
import 'buddy/posts_api.dart';
import 'buddy/routines_api.dart';
import 'buddy/spaces_api.dart';
import 'buddy/tools_api.dart';
import 'buddy/voice_api.dart';

export '../../domain/models/theme_pack_remote.dart';

/// Everything Buddy asks of the node, one mixin for each area.
class BuddyService extends BuddyApi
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
  BuddyService(super.client);
}

