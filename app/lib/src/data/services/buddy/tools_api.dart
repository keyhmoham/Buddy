import 'dart:async';

import '../../../domain/models/mcp_directory.dart';
import 'agents_api.dart';
import 'buddy_api.dart';

/// Tools and MCP servers of a space.
mixin ToolsApi on BuddyApi, AgentsApi {
  /// Whether this node has the directory set up.
  Future<bool> glamaEnabled() async {
    final resp = await client.call('tools', 'glama_status');
    return (resp.body as Map?)?['enabled'] == true;
  }

  /// Searches the directory (the newest and best first when [query] is empty).
  Future<GlamaPage> glamaSearch(
      {String query = '',
      List<String> attributes = const [],
      String after = '',
      int first = 20}) async {
    final resp = await client.call('tools', 'glama_search',
        body: {
          if (query.isNotEmpty) 'query': query,
          if (attributes.isNotEmpty) 'attributes': attributes,
          if (after.isNotEmpty) 'after': after,
          'first': first,
        },
        requestTimeout: const Duration(seconds: 30));
    return GlamaPage.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// What the directory can be narrowed by.
  Future<List<GlamaFilter>> glamaAttributes() async {
    final resp = await client.call('tools', 'glama_attributes');
    final list = (resp.body as Map?)?['attributes'] as List? ?? const [];
    return [
      for (final a in list)
        if (a is Map)
          GlamaFilter(key: '${a['key'] ?? ''}', name: '${a['name'] ?? ''}'),
    ];
  }

  /// One server of the directory, with the tools it advertises.
  Future<GlamaConnector> glamaGet(String key) async {
    final resp = await client.call('tools', 'glama_get', body: {'key': key});
    return GlamaConnector.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// Adds an MCP server to a space as a plugin: a server of the directory
  /// ([key]) or one by its address ([url]). The node asks the server what it
  /// wants of the person first, so one that is down, or is not MCP, is reported
  /// at once.
  Future<McpInstalled> mcpInstall(
      {required String spaceId,
      String key = '',
      String url = '',
      String name = '',
      Map<String, String> headers = const {}}) async {
    final resp = await client.call('tools', 'mcp_install',
        body: {
          'source': key.isNotEmpty ? 'glama' : 'custom',
          if (key.isNotEmpty) 'key': key,
          if (url.isNotEmpty) 'url': url,
          if (name.isNotEmpty) 'name': name,
          if (headers.isNotEmpty) 'headers': headers,
          'space': spaceId,
        },
        requestTimeout: const Duration(minutes: 1));
    return McpInstalled.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// Begins signing the caller in to a server at its own provider (OAuth 2.1
  /// with PKCE, run by the node). Open the answer's `authorization_url`, then
  /// [mcpConnectFinish] with the code the provider sends back.
  Future<ConnectStart> mcpConnectStart(
      {required String botId,
      required String spaceId,
      required String redirectUri,
      String clientId = '',
      String clientSecret = '',
      bool reconnect = false,
      bool freshClient = false}) async {
    final resp = await client.call('tools', 'mcp_connect_start',
        body: {
          'bot': botId,
          'space': spaceId,
          'redirect_uri': redirectUri,
          if (clientId.isNotEmpty) 'client_id': clientId,
          if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
          if (reconnect) 'reconnect': true,
          if (freshClient) 'fresh_client': true,
        },
        requestTimeout: const Duration(seconds: 45));
    return ConnectStart.fromJson((resp.body as Map?)?.cast<String, dynamic>() ?? const {});
  }

  /// Finishes a sign-in with the code the provider sent back: the node keeps
  /// the connection, sealed; no token returns here.
  Future<void> mcpConnectFinish(String state, String code) async {
    await client.call('tools', 'mcp_connect_finish',
        body: {'state': state, 'code': code},
        requestTimeout: const Duration(seconds: 45));
  }

  /// Connects the caller to a server with a key they hold (a login with
  /// [username]; under another header with [header]). The node checks it with
  /// the server before keeping it.
  Future<void> mcpConnectToken(String botId, String spaceId, String token,
      {String username = '', String header = ''}) async {
    await client.call('tools', 'mcp_connect_token',
        body: {
          'bot': botId,
          'space': spaceId,
          'token': token.trim(),
          if (username.isNotEmpty) 'username': username,
          if (header.isNotEmpty) 'header': header,
        },
        requestTimeout: const Duration(seconds: 45));
  }

  /// Forgets the caller's connection to a server.
  Future<void> mcpDisconnect(String botId) async {
    await client.call('tools', 'mcp_disconnect', body: {'bot': botId});
  }

  /// Which servers of the directory a space already has, by their key: the
  /// space's apps that the node knows came from the directory.
  Future<Set<String>> directoryKeysIn(String spaceId) async {
    final bots = await fetchSpaceBots(spaceId);
    final ids = {for (final b in bots) b.id};
    final resp =
        await client.call('tools', 'commands_list', body: {'space': spaceId});
    final list = (resp.body as Map?)?['tools'] as List? ?? const [];
    return {
      for (final t in list)
        if (t is Map &&
            t['source'] == 'glama' &&
            ids.contains('${t['bot_id']}') &&
            '${t['source_key'] ?? ''}'.isNotEmpty)
          '${t['source_key']}',
    };
  }

  /// Whether a tool needs each person's own account ("user") and whether the
  /// caller connected theirs in the project. A tool that is not an MCP
  /// server reads as shared and connected.
  Future<({String auth, bool connected, String name})> toolConnection(
      String botId, String spaceId) async {
    final resp = await client
        .call('tools', 'commands_list', body: {'bot': botId, 'space': spaceId});
    final m = (resp.body as Map?) ?? const {};
    return (
      auth: '${m['auth'] ?? ''}',
      connected: m['connected'] != false,
      name: '${m['name'] ?? ''}',
    );
  }

  /// How a person connects their own account to a connector app (Google, a
  /// broker like Composio): its `connect` description ({namespace, start,
  /// status, disconnect} or {url}), or null for any other app.
  Future<Map<String, dynamic>?> appAccount(String botId, String spaceId) async {
    final resp = await client
        .call('tools', 'commands_list', body: {'bot': botId, 'space': spaceId});
    final m = (resp.body as Map?) ?? const {};
    final connect = m['connect'];
    if (m['auth'] != 'account' || connect is! Map) return null;
    return connect.cast<String, dynamic>();
  }

  /// Every tool's connection state in a project, by bot id.
  Future<Map<String, ({String auth, bool connected, String name})>>
      toolConnections(String spaceId) async {
    final resp =
        await client.call('tools', 'commands_list', body: {'space': spaceId});
    final list = (resp.body as Map?)?['tools'] as List? ?? const [];
    return {
      for (final t in list)
        if (t is Map)
          '${t['bot_id']}': (
            auth: '${t['auth'] ?? ''}',
            connected: t['connected'] != false,
            name: '${t['name'] ?? ''}',
          ),
    };
  }

  /// The MCP apps the caller can add to a space: their own and those the
  /// node's admins listed for everyone (`tools.commands_list`).
  Future<List<({String id, String name, String auth, String avatar})>> mcpCatalog() async {
    final resp = await client.call('tools', 'commands_list');
    final list = (resp.body as Map?)?['tools'] as List? ?? const [];
    return [
      for (final t in list)
        if (t is Map)
          (
            id: '${t['bot_id']}',
            name: '${t['name'] ?? ''}',
            auth: '${t['auth'] ?? ''}',
            avatar: '${t['avatar'] ?? ''}'
          ),
    ];
  }

  /// Registers a remote MCP server as a tool the caller owns. With [auth]
  /// "user" each person connects their own account and the node does not
  /// call the server now; otherwise it checks that the server answers.
  /// Returns the new tool's bot id.
  Future<String> mcpRegister(
      {required String name,
      required String url,
      String auth = '',
      String token = '',
      Map<String, dynamic> descriptor = const {}}) async {
    final resp = await client.call('tools', 'mcp_register',
        body: {
          'name': name,
          'url': url,
          if (auth.isNotEmpty) 'auth': auth,
          if (token.isNotEmpty) 'token': token,
          if (descriptor.isNotEmpty) 'descriptor': descriptor,
        },
        requestTimeout: const Duration(minutes: 1));
    return '${(resp.body as Map?)?['bot_id'] ?? ''}';
  }
}
