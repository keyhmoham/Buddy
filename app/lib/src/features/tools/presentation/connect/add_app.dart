import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../data/repositories/my_places.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../data/app_catalog.dart';
import 'mcp_connect_form.dart';
import 'mcp_directory_view.dart';
import 'mcp_sign_in.dart';

/// Adds an app to the space [spaceId]: one of this node, one the person made,
/// one of the directory, or one by its address. An app that runs with each
/// person's own account asks them to sign in right after it is added. Returns
/// whether something was added, however the sheet was closed.
Future<bool> showAddApp(BuildContext context, {required String spaceId}) async {
  var added = false;
  await showAppForm<void>(context, AddAppSheet(spaceId: spaceId, onAdded: () => added = true));
  return added;
}

/// Why a server could not be added, in words a person can act on.
String mcpAddFailure(Object error) {
  final text = errorText(error);
  if (RegExp(r'HTTP 404').hasMatch(text)) {
    return appL10n.thatAddressAnsweredNotFoundCheck;
  }
  if (RegExp(r'HTTP 30\d').hasMatch(text)) {
    return appL10n.thatAddressRedirectsSomewhereElsePaste;
  }
  if (RegExp(r'HTTP 40[56]|no JSON-RPC result|initialization was refused|not as an MCP server').hasMatch(text)) {
    return appL10n.thatAddressAnsweredButNotAs;
  }
  if (RegExp(
    r'not reachable|could not be reached|no such host|timeout|deadline|connection refused',
    caseSensitive: false,
  ).hasMatch(text)) {
    return appL10n.theServerCouldNotBeReached;
  }
  return mcpSignInMessage(error);
}

class AddAppSheet extends ConsumerStatefulWidget {
  const AddAppSheet({super.key, required this.spaceId, required this.onAdded});
  final String spaceId;
  final VoidCallback onAdded;

  @override
  ConsumerState<AddAppSheet> createState() => _AddAppSheetState();
}

class _AddAppSheetState extends ConsumerState<AddAppSheet> {
  final _search = TextEditingController();
  Timer? _typing;
  String _words = '';

  /// The app being added, by its id.
  String? _busy;

  /// Why an app was not added, said on its row.
  final _problems = <String, String>{};

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String raw) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _words = searchTerm(raw));
    });
  }

  /// Adds the app to the space, then asks for the person's sign-in when it
  /// runs with each person's own account. A cancelled sign-in takes the app
  /// back out, so the space only gets apps the person finished adding.
  Future<void> _add(CatalogApp app) async {
    // Taken now: the app is taken back out even when this sheet is gone.
    final service = ref.read(buddyServiceProvider);
    final name = _nameOf(app);
    setState(() {
      _busy = app.id;
      _problems.remove(app.id);
    });
    String? problem;
    try {
      await service.addBotToSpace(widget.spaceId, app.id);
      if (!mounted) return;
      if (personalApp(app.auth) && !await connectMcpTool(context, botId: app.id, spaceId: widget.spaceId, name: name)) {
        problem = appL10n.signInWasCancelledSoWas(name);
        await service.removeBotFromSpace(widget.spaceId, app.id).catchError((_) {
          // It is still in the space; let the caller show it.
          widget.onAdded();
        });
      }
    } catch (e) {
      problem = mcpAddFailure(e);
    }
    if (problem == null) widget.onAdded();
    if (!mounted) return;
    if (problem == null) return Navigator.pop(context);
    setState(() {
      _busy = null;
      _problems[app.id] = problem!;
    });
  }

  Future<void> _addByAddress() async {
    final added = await showAppForm<bool>(
      context,
      _AddressForm(spaceId: widget.spaceId, onAdded: widget.onAdded),
      maxWidth: 460,
    );
    if (added == true && mounted) Navigator.pop(context);
  }

  static String _nameOf(CatalogApp app) => app.name.isEmpty ? app.id : app.name;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return SingleChildScrollView(
      padding: context.insets(EdgeInsets.fromLTRB(16, compact ? 0 : 16, 16, 16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 4)),
            child: PanelHeader(
              title: context.l10n.addAnApp,
              subtitle: context.l10n.appsGiveThisSpaceSAgents,
              onClose: () => Navigator.pop(context),
            ),
          ),
          SizedBox(height: context.space(12)),
          SoftSearchField(controller: _search, hintText: context.l10n.searchApps, onChanged: _typed),
          ..._here(context),
          McpDirectoryView(
            spaceId: widget.spaceId,
            words: _words,
            installed: ref.watch(installedServersProvider(widget.spaceId)).value ?? const {},
            onInstalled: () {
              widget.onAdded();
              ref.invalidate(spaceBotsProvider(widget.spaceId));
            },
          ),
          SectionTitle(context.l10n.notListed),
          ListCard(
            children: [
              QuietTile(
                icon: AppIcons.link,
                label: context.l10n.addByAddress,
                subtitle: context.l10n.pasteTheAddressItsMakerGives,
                onTap: _busy == null ? _addByAddress : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The apps that are here already, with nothing to install.
  List<Widget> _here(BuildContext context) {
    final read = ref.watch(appCatalogProvider(widget.spaceId));
    final apps = read.value;
    if (apps == null) {
      return [
        SectionTitle(context.l10n.onThisNode),
        if (read.error case final error? when !read.isLoading)
          SettingsError(mcpSignInMessage(error), onRetry: () => ref.invalidate(appCatalogProvider(widget.spaceId)))
        else
          const SkeletonList(itemCount: 3, padding: EdgeInsets.zero),
      ];
    }
    final words = _words.toLowerCase();
    final shown = [
      for (final app in apps)
        if (_nameOf(app).toLowerCase().contains(words)) app,
    ];
    if (shown.isEmpty) return const [];
    return [
      SectionTitle(context.l10n.onThisNode),
      ListCard(
        children: [
          for (final app in shown)
            AppToAdd(
              name: _nameOf(app),
              picture: BotAvatar.fromFields(id: app.id, name: _nameOf(app), kind: 'tool', avatar: app.avatar, size: 44),
              about: personalApp(app.auth) ? context.l10n.signInWithYourOwnAccount : context.l10n.readyToUse,
              problem: _problems[app.id] ?? '',
              busy: _busy == app.id,
              onAdd: _busy == null ? () => _add(app) : null,
            ),
        ],
      ),
    ];
  }
}

/// An app on a list of apps to add.
class AppToAdd extends StatelessWidget {
  const AppToAdd({
    super.key,
    required this.name,
    required this.picture,
    required this.about,
    required this.onAdd,
    this.below,
    this.mark,
    this.problem = '',
    this.busy = false,
    this.added = false,
    this.onTap,
  });
  final String name, about, problem;
  final Widget picture;
  final Widget? below, mark;
  final bool busy, added;
  final VoidCallback? onAdd, onTap;

  @override
  Widget build(BuildContext context) => AppRow(
    title: name,
    leading: picture,
    mark: mark,
    onTap: onTap,
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(about, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
        ?below,
        if (problem.isNotEmpty)
          Text(problem, style: AppRow.subtitleStyle(context).copyWith(color: context.palette.danger)),
      ],
    ),
    end: added
        ? Semantics(
            label: context.l10n.added2,
            child: SizedBox.square(
              dimension: 44,
              child: Icon(AppIcons.check, size: context.iconSize(20), color: context.palette.accentText),
            ),
          )
        : RowButton(label: context.l10n.add2, busy: busy, onPressed: onAdd),
  );
}

/// Adds an app by its address. The node asks it what it wants of the person
/// first (nothing, a sign-in page, or a key), records it and adds it to the
/// space. One that is down, or is no app, is told at once.
class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({required this.spaceId, required this.onAdded});
  final String spaceId;
  final VoidCallback onAdded;

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  bool _busy = false;
  String _problem = '';

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final address = _address.text.trim();
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(address)) {
      setState(() => _problem = appL10n.data('Paste the server’s https address.'));
      return;
    }
    final typed = _name.text.trim();
    setState(() {
      _busy = true;
      _problem = '';
    });
    try {
      final app = await ref
          .read(buddyServiceProvider)
          .mcpInstall(
            spaceId: widget.spaceId,
            url: address,
            name: typed.isEmpty ? Uri.tryParse(address)?.host ?? appL10n.myApp : typed,
          );
      widget.onAdded();
      if (!mounted) return;
      final next = app.next;
      final done =
          next.kind == 'done' ||
          await connectMcpTool(
            context,
            botId: app.botId,
            spaceId: widget.spaceId,
            name: app.name,
            credential: next.credential,
            startWithKey: next.kind == 'token',
          );
      if (!mounted) return;
      if (done) return Navigator.pop(context, true);
      setState(() {
        _busy = false;
        _problem = context.l10n.wasAddedSignInToIt(app.name);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = mcpAddFailure(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.addByAddress,
    submit: context.l10n.addApp,
    busy: _busy,
    error: _problem,
    onSubmit: _add,
    children: [
      AppTextField(
        controller: _address,
        label: context.l10n.serverAddress,
        hint: 'https://example.com/mcp',
        help: context.l10n.pasteTheAddressItsMakerGives,
        code: true,
        autofocus: true,
        enabled: !_busy,
        keyboard: TextInputType.url,
        action: TextInputAction.next,
      ),
      AppTextField(
        controller: _name,
        label: context.l10n.nameOptional,
        hint: 'GitHub',
        enabled: !_busy,
        onSubmitted: (_) => _add(),
      ),
    ],
  );
}
