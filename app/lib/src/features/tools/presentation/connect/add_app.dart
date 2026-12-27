import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/bot.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import 'mcp_connect_dialog.dart';
import 'mcp_directory_view.dart';
import 'mcp_sign_in.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/my_bots.dart';

/// Adds an app to the space [spaceId]: one from the node's catalog, one the
/// person made, or an MCP server the person names by its address. An app that runs with each person's own
/// account asks them to sign in right after it is added. Returns whether
/// something was added. Opens as a dialog on wide screens and a bottom sheet
/// on phones, like the app's other forms.
Future<bool> showAddApp(BuildContext context,
        {required String spaceId}) async =>
    await showAppForm<bool>(
        context, AddAppDialog( spaceId: spaceId)) ==
    true;

/// Whether a server refused because it wants a sign-in.
bool mcpNeedsSignIn(Object error) =>
    RegExp(r'HTTP 40[13]\b|unauthor|forbidden', caseSensitive: false)
        .hasMatch('$error');

/// Why a server could not be added, in words a person can act on.
String mcpAddFailure(Object error) {
  final text = '$error';
  if (RegExp(r'HTTP 404').hasMatch(text)) {
    return appL10n.thatAddressAnsweredNotFoundCheck;
  }
  if (RegExp(r'HTTP 30\d').hasMatch(text)) {
    return appL10n.thatAddressRedirectsSomewhereElsePaste;
  }
  if (RegExp(r'HTTP 40[56]|no JSON-RPC result|initialization was refused|not as an MCP server')
      .hasMatch(text)) {
    return appL10n.thatAddressAnsweredButNotAs;
  }
  if (RegExp(r'not reachable|could not be reached|no such host|timeout|deadline|connection refused',
          caseSensitive: false)
      .hasMatch(text)) {
    return appL10n.theServerCouldNotBeReached;
  }
  return mcpSignInMessage(error);
}

class AddAppDialog extends ConsumerStatefulWidget {
  const AddAppDialog({super.key, required this.spaceId});
  final String spaceId;

  @override
  ConsumerState<AddAppDialog> createState() => _AddAppDialogState();
}

class _AddAppDialogState extends ConsumerState<AddAppDialog> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  List<({String id, String name, String auth, String avatar})> _catalog = const [];
  bool _loading = true;
  String? _busy; // what is being added, by id ('custom' for a new server)
  String? _step;
  String? _error;
  bool _added = false;
  Set<String> _directoryKeys = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object>([
        ref.read(buddyServiceProvider).mcpCatalog(),
        ref.read(buddyServiceProvider).fetchSpaceBots(widget.spaceId),
        // The person's own apps; best-effort, the catalog stands alone.
        ref.read(myBotsProvider.future).catchError((_) => const <Bot>[]),
        // Which servers of the directory the space has; best-effort too.
        ref.read(buddyServiceProvider)
            .directoryKeysIn(widget.spaceId)
            .catchError((_) => <String>{}),
      ]);
      final inSpace = {for (final b in results[1] as List<Bot>) b.id};
      final catalog =
          results[0] as List<({String id, String name, String auth, String avatar})>;
      final listed = {for (final t in catalog) t.id};
      if (!mounted) return;
      setState(() {
        _directoryKeys = results[3] as Set<String>;
        _catalog = [
          for (final t in catalog)
            if (!inSpace.contains(t.id)) t,
          for (final b in results[2] as List<Bot>)
            if (b.isTool &&
                !b.isSandbox &&
                !inSpace.contains(b.id) &&
                !listed.contains(b.id))
              (id: b.id, name: b.name, auth: '', avatar: b.avatar),
        ];
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = mcpSignInMessage(e);
        });
      }
    }
  }

  /// Adds the app to the space, then asks for the person's sign-in when it
  /// runs with each person's own account. A cancelled sign-in takes the app
  /// back out, so the space only gets apps the person finished adding.
  Future<void> _attach(String botId, String name, String auth) async {
    setState(() => _step = inLanguage('Adding $name…', 'افزودن $name…'));
    await ref.read(buddyServiceProvider).addBotToSpace(widget.spaceId, botId);
    if (!mounted) return;
    setState(() => _step = null);
    if (personalApp(auth)) {
      final connected = await connectMcpTool(context,
          botId: botId, spaceId: widget.spaceId, name: name);
      if (!connected) {
        try {
          await ref.read(buddyServiceProvider).removeBotFromSpace(widget.spaceId, botId);
        } catch (_) {
          // It is still in the space; let the caller show it.
          _added = true;
          rethrow;
        }
        if (mounted) {
          setState(() {
            _busy = null;
            _error = context.l10n.signInWasCancelledSoWas(name);
          });
        }
        return;
      }
    }
    _added = true;
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _addFromCatalog(
      ({String id, String name, String auth, String avatar}) t) async {
    setState(() {
      _busy = t.id;
      _error = null;
    });
    try {
      await _attach(t.id, t.name.isEmpty ? appL10n.data('this app') : t.name, t.auth);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _step = null;
          _error = mcpAddFailure(e);
        });
      }
    }
  }

  /// Adds a server by its address: the node asks it what it wants of the
  /// person first (open, a sign-in page, or a key), records it and adds it
  /// to the space. A server that is down, or is not MCP, is told at once.
  Future<void> _addServer() async {
    final url = _url.text.trim();
    var name = _name.text.trim();
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) {
      setState(() => _error = appL10n.data('Paste the server’s https address.'));
      return;
    }
    if (name.isEmpty) name = Uri.tryParse(url)?.host ?? context.l10n.myApp;
    setState(() {
      _busy = 'custom';
      _error = null;
      _step = context.l10n.checkingTheServer;
    });
    try {
      final res = await ref.read(buddyServiceProvider)
          .mcpInstall(spaceId: widget.spaceId, url: url, name: name);
      _added = true;
      if (!mounted) return;
      setState(() => _step = null);
      final next = res.next;
      if (next.kind != 'done') {
        final connected = await connectMcpTool(context,
            botId: res.botId,
            spaceId: widget.spaceId,
            name: res.name,
            credential: next.credential,
            startWithKey: next.kind == 'token');
        if (!connected) {
          if (mounted) {
            setState(() {
              _busy = null;
              _error =
                  context.l10n.wasAddedSignInToIt(res.name);
            });
          }
          return;
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _step = null;
          _error = mcpAddFailure(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _busy != null;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          padding: context.insets(EdgeInsets.fromLTRB(24, compact ? 4 : 24, 24, 8)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: ShapeDecoration(
                  color: ThemeRoles.wellFill(context),
                  shape: context.style.shape(context.corner(16)),
                ),
                child: Icon(AppIcons.puzzle,
                    color: ThemeRoles.wellInk(context), size: context.iconSize(22)),
              ),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Text(context.l10n.addAnApp,
                    style: TextStyle(
                        fontSize: context.text.heading,
                        height: 1.15,
                        letterSpacing: -.3,
                        fontWeight: context.weight(700))),
              ),
            ]),
            SizedBox(height: context.space(8)),
            Text(context.l10n.appsGiveThisSpaceSAgents,
                style: TextStyle(
                    fontSize: context.text.label, height: 1.4, color: scheme.onSurfaceVariant)),
            SizedBox(height: context.space(14)),
            McpDirectoryView(
              spaceId: widget.spaceId,
              installed: _directoryKeys,
              onInstalled: () {
                _added = true;
                unawaited(_load());
              },
            ),
            const Divider(height: 28),
            Text(context.l10n.onThisNode,
                style: TextStyle(fontWeight: context.weight(700))),
            SizedBox(height: context.space(6)),
            if (_loading)
              const SkeletonList(itemCount: 3, padding: EdgeInsets.zero)
            else if (_catalog.isEmpty)
              Text(context.l10n.everyAvailableAppIsAlreadyHere,
                  style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final t in _catalog)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: BotAvatar.fromFields(
                    id: t.id,
                    name: t.name.isEmpty ? t.id : t.name,
                    kind: 'tool',
                    avatar: t.avatar,
                    size: 28),
                  title: Text(t.name.isEmpty ? t.id : t.name),
                  subtitle: Text(personalApp(t.auth)
                      ? context.l10n.signInWithYourOwnAccount
                      : context.l10n.readyToUse),
                  trailing: _busy == t.id
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : FilledButton.tonal(
                          onPressed: busy ? null : () => _addFromCatalog(t),
                          child: Text(context.l10n.add2)),
                ),
            const Divider(height: 28),
            Text(context.l10n.orConnectAnMcpServerBy,
                style: TextStyle(fontWeight: context.weight(700))),
            SizedBox(height: context.space(10)),
            TextField(
                controller: _name,
                enabled: !busy,
                decoration: InputDecoration(
                    labelText: context.l10n.name,
                    hintText: 'GitHub',
                    border: const OutlineInputBorder())),
            SizedBox(height: context.space(10)),
            TextField(
                controller: _url,
                enabled: !busy,
                keyboardType: TextInputType.url,
                onSubmitted: (_) => busy ? null : _addServer(),
                decoration: InputDecoration(
                    labelText: context.l10n.serverAddress,
                    hintText: 'https://example.com/mcp',
                    border: const OutlineInputBorder())),
            SizedBox(height: context.space(10)),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                  onPressed: busy ? null : _addServer,
                  icon: _busy == 'custom'
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(AppIcons.link),
                  label: Text(context.l10n.addServer)),
            ),
            if (_step != null) ...[
              SizedBox(height: context.space(8)),
              Text(_step!,
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
            if (_error != null) ...[
              SizedBox(height: context.space(8)),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
          ]),
        ),
      ),
      const Divider(height: 1),
      Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(24, 10, 24, 14)),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(_added),
              child: Text(context.l10n.close)),
        ]),
      ),
    ]);
  }
}
