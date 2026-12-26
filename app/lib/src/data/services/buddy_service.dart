import 'buddy/auth_api.dart';
import 'buddy/spaces_api.dart';
import 'buddy/accounts_api.dart';
import 'buddy/files_api.dart';
import 'buddy/messages_api.dart';
import 'buddy/agents_api.dart';
import 'buddy/tools_api.dart';
import 'buddy/desk_api.dart';
import 'buddy/posts_api.dart';
import 'buddy/market_api.dart';
import 'buddy/routines_api.dart';
import 'buddy/voice_api.dart';
import 'buddy/admin_api.dart';
import 'buddy/buddy_api.dart';

export '../../domain/models/theme_pack_remote.dart';

/// Contract keys for the per-bot entity store. These are set at runtime and
/// mirror the backend bot contract, so new entity types can be added without
/// client changes.
abstract final class BotEntityKeys {
  static const backend = 'backend';
  static const spec = 'spec';
  static const frontend = 'frontend';
  static const resources = 'resources';
  static const cost = 'cost';
  static const widgetDsl = 'widget_dsl';
  static const backendSecret = 'backend_secret';
  static const staticPrefix = 'static/';
  static const assetsPrefix = 'assets/';
}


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
        PostsApi,
        MarketApi,
        RoutinesApi,
        VoiceApi,
        AdminApi {
  BuddyService(super.client);
}


/// How a node takes new people and signs them in (`auth.config`).
class AuthConfig {
  const AuthConfig({
    this.signup = 'open',
    this.emailVerify = false,
    this.google = false,
    this.googleClientId = '',
    this.apple = false,
  });

  factory AuthConfig.fromJson(Map<String, dynamic> json) => AuthConfig(
        signup: switch ('${json['signup'] ?? ''}'.trim().toLowerCase()) {
          'invite' => 'invite',
          'closed' => 'closed',
          _ => 'open',
        },
        emailVerify: json['email_verify'] == true,
        google: json['google'] == true,
        googleClientId: '${json['google_client_id'] ?? ''}'.trim(),
        apple: json['apple'] == true,
      );

  /// `open` (anyone), `invite` (only with an invite code) or `closed`.
  final String signup;

  /// A new account signs in only after its email is verified.
  final bool emailVerify;
  final bool google;
  final String googleClientId;
  final bool apple;

  bool get inviteOnly => signup == 'invite';
  bool get signupClosed => signup == 'closed';
}
