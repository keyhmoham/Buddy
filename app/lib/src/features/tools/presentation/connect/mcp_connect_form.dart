import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/copy_box.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../domain/models/mcp_directory.dart';
import 'mcp_sign_in.dart';

/// Asks the person to connect their own account to the tool [botId] in the
/// project [spaceId]: sign in with the provider (OAuth), with an OAuth client
/// they created when the provider requires one, or with a token. Returns
/// whether it is connected.
Future<bool> connectMcpTool(
  BuildContext context, {
  required String botId,
  required String spaceId,
  required String name,
  bool reconnect = false,
  OAuthOpener? open,
  String credential = '',
  bool startWithKey = false,
}) async {
  final service = context.read(buddyServiceProvider);
  // A connector app (Google, a broker) connects an account of the person's
  // own, the same for every project, rather than an MCP sign-in.
  Map<String, dynamic>? account;
  try {
    account = await service.appAccount(botId, spaceId);
  } catch (_) {}
  if (!context.mounted) return false;
  if (account != null) {
    return connectAppAccount(context, account, name: name);
  }
  return await showAppForm<bool>(
        context,
        McpConnectForm(
          sign: McpSignIn(service),
          botId: botId,
          spaceId: spaceId,
          name: name,
          reconnect: reconnect,
          open: open,
          credential: credential,
          startWithKey: startWithKey,
        ),
        maxWidth: 460,
      ) ==
      true;
}

/// Whether each person connects their own account to an app: an MCP server
/// they sign in to ("user"), or a connector app ("account").
bool personalApp(String auth) => auth == 'user' || auth == 'account';

/// Connects the person's account to a connector app: through the namespace
/// serving it (its consent page in the browser), or at the broker's site.
/// Returns whether it is connected.
Future<bool> connectAppAccount(BuildContext context, Map<String, dynamic> connect, {required String name}) async {
  final service = context.read(buddyServiceProvider);
  final ns = '${connect['namespace'] ?? ''}';
  final label = '${connect['label'] ?? 'account'}';
  if (ns.isEmpty) {
    final url = Uri.tryParse('${connect['url'] ?? ''}');
    if (url != null && url.hasScheme) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
    return true;
  }
  try {
    final out = await service.invokeAction(ns, '${connect['start'] ?? 'connect_start'}', body: {'return': '/'});
    final url = Uri.tryParse('${out is Map ? out['url'] : ''}');
    if (url == null || !url.hasScheme) return false;
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) {
      context.showMessage(errorText(e));
    }
    return false;
  }
  if (!context.mounted) return false;
  await showNote(context, title: context.l10n.connectYour(label), text: context.l10n.signInToInYourBrowser(name));
  try {
    final status = await service.invokeAction(ns, '${connect['status'] ?? 'status'}');
    return status is Map && status['connected'] == true;
  } catch (_) {
    return false;
  }
}

/// After a per-person tool is added to a project, asks to connect it when the
/// caller has not yet. Returns whether it ends up connected (true for a tool
/// everyone shares).
Future<bool> connectMcpToolIfNeeded(
  BuildContext context, {
  required String botId,
  required String spaceId,
  required String name,
}) async {
  final service = context.read(buddyServiceProvider);
  try {
    final state = await service.toolConnection(botId, spaceId);
    if (!personalApp(state.auth) || state.connected) return true;
  } catch (_) {
    return false; // not an MCP tool, or the node could not say
  }
  if (!context.mounted) return false;
  return connectMcpTool(context, botId: botId, spaceId: spaceId, name: name);
}

class McpConnectForm extends StatefulWidget {
  const McpConnectForm({
    super.key,
    required this.sign,
    required this.botId,
    required this.spaceId,
    required this.name,
    this.reconnect = false,
    this.open,
    this.credential = '',
    this.startWithKey = false,
  });

  final McpSignIn sign;
  final String botId;
  final String spaceId;
  final String name;
  final bool reconnect;
  final OAuthOpener? open;

  /// What the server's key is called (api_key, basic), when known.
  final String credential;

  /// Opens on the key field: the server has no sign-in page.
  final bool startWithKey;

  @override
  State<McpConnectForm> createState() => _McpConnectFormState();
}

class _McpConnectFormState extends State<McpConnectForm> {
  final _key = TextEditingController();
  final _username = TextEditingController();
  final _header = TextEditingController();
  final _clientId = TextEditingController();
  final _clientSecret = TextEditingController();
  bool _busy = false;
  late bool _keyMode = widget.startWithKey;
  late String _credential = widget.credential;
  String? _error;

  /// Set when the provider wants an OAuth client: the redirect to create it with.
  String? _clientRedirect;

  @override
  void dispose() {
    _key.dispose();
    _username.dispose();
    _header.dispose();
    _clientId.dispose();
    _clientSecret.dispose();
    super.dispose();
  }

  // Runs inside the tap: on the web the sign-in window has to open before
  // anything is awaited.
  Future<void> _signIn() async {
    if (_clientRedirect != null && _clientId.text.trim().isEmpty) {
      setState(() => _error = appL10n.data('Paste the client id you created first.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final out = await widget.sign.connect(
        context,
        botId: widget.botId,
        spaceId: widget.spaceId,
        clientId: _clientId.text.trim(),
        clientSecret: _clientSecret.text.trim(),
        reconnect: widget.reconnect,
        open: widget.open,
      );
      if (!mounted) return;
      if (out.needsToken) {
        // No sign-in page: the person pastes the key the app takes.
        setState(() {
          _busy = false;
          _keyMode = true;
          _credential = out.credential;
        });
        return;
      }
      Navigator.of(context).pop(true);
    } on McpNeedsClient catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _clientRedirect = e.redirectUri;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = mcpSignInMessage(e);
        });
      }
    }
  }

  Future<void> _saveKey() async {
    final fields = credentialFields(_credential);
    if (_key.text.trim().isEmpty || (fields.username && _username.text.trim().isEmpty)) {
      setState(
        () => _error = fields.username
            ? appL10n.data('Enter the username and password first.')
            : appL10n.data('Paste the key first.'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.sign.connectWithToken(
        widget.botId,
        widget.spaceId,
        _key.text,
        username: fields.username ? _username.text.trim() : '',
        header: fields.header ? _header.text.trim() : '',
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = mcpSignInMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: widget.reconnect ? context.l10n.reconnect2(widget.name) : context.l10n.connect3(widget.name),
    subtitle: [
      context.l10n.eachPersonConnectsTheirOwnAccount(widget.name),
      if (_keyMode)
        credentialFields(_credential).username
            ? context.l10n.useTheLoginGaveYou(widget.name)
            : context.l10n.thisAppHasNoSignIn,
    ].join(' '),
    cancel: context.l10n.notNow,
    submit: _keyMode ? context.l10n.connect : context.l10n.signInWith(widget.name),
    busy: _busy,
    error: _error ?? '',
    onSubmit: _keyMode ? _saveKey : _signIn,
    children: _keyMode ? _keyFields(context) : _signInFields(context),
  );

  void _switch({required bool toKey}) => setState(() {
    _keyMode = toKey;
    _error = null;
  });

  List<Widget> _signInFields(BuildContext context) => [
    if (_clientRedirect case final redirect?) ...[
      Text(context.l10n.thisProviderNeedsAnOauthClient(widget.name)),
      CopyBox(redirect, label: context.l10n.returnAddress),
      AppTextField(controller: _clientId, label: context.l10n.clientId, code: true),
      AppTextField(controller: _clientSecret, label: context.l10n.clientSecretIfItHasOne, obscure: true),
    ],
    WideButton(
      quiet: true,
      label: context.l10n.useAKeyOrTokenInstead,
      onPressed: _busy ? null : () => _switch(toKey: true),
    ),
  ];

  List<Widget> _keyFields(BuildContext context) {
    final fields = credentialFields(_credential);
    return [
      if (fields.username) AppTextField(controller: _username, label: context.l10n.username, autofocus: true),
      AppTextField(
        controller: _key,
        label: context.l10n.data(fields.label),
        hint: context.l10n.data(fields.hint),
        help: context.l10n.itIsCheckedWithTheApp,
        obscure: true,
        autofocus: !fields.username,
        onSubmitted: (_) => _saveKey(),
      ),
      if (fields.header)
        AppTextField(
          controller: _header,
          label: context.l10n.headerOptional,
          hint: context.l10n.authorization,
          code: true,
        ),
      if (!widget.startWithKey)
        WideButton(
          quiet: true,
          label: context.l10n.signInInstead,
          onPressed: _busy ? null : () => _switch(toKey: false),
        ),
    ];
  }
}
