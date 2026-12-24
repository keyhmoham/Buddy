import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/theme_chrome.dart';
import '../../../core/theme/theme_surface.dart';
import '../../../data/services/buddy_service.dart';
import '../domain/mcp_directory.dart';
import 'mcp_connect_dialog.dart';
import 'mcp_sign_in.dart';
import 'oauth_window.dart';

/// Why adding a server failed, in words a person can act on.
String mcpInstallFailure(Object error) {
  final text = '$error';
  if (RegExp(
    r'could not be reached|having trouble|not answering',
    caseSensitive: false,
  ).hasMatch(text)) {
    return mcpSignInMessage(error);
  }
  if (RegExp(r'not as an MCP server').hasMatch(text)) {
    return appL10n.thatAppAnsweredButNotAs;
  }
  return mcpSignInMessage(error);
}

/// A link out of the app (Glama's licence asks that listings are linked).
class ExternalLink extends StatelessWidget {
  const ExternalLink({super.key, required this.url, required this.label});
  final String url;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () {
        final uri = Uri.tryParse(url);
        if (uri != null && uri.hasScheme) {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
      },
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: scheme.primary,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}

/// Browse the Glama directory of MCP servers and add one to a space with one
/// tap. The node reads the directory; the person signs in at the app's own
/// website (or pastes its key) and the connection is theirs, in every space.
class McpDirectoryView extends StatefulWidget {
  const McpDirectoryView({
    super.key,
    required this.service,
    required this.spaceId,
    required this.installed,
    required this.onInstalled,
    this.sign,
  });

  final BuddyService service;
  final String spaceId;

  /// Keys of the directory servers this space already has.
  final Set<String> installed;

  /// A server was added (or connected): the space's lists are read again.
  final VoidCallback onInstalled;

  /// Replaces the sign-in flow (tests).
  final McpSignIn? sign;

  @override
  State<McpDirectoryView> createState() => _McpDirectoryViewState();
}

class _McpDirectoryViewState extends State<McpDirectoryView> {
  final _search = TextEditingController();
  Timer? _debounce;
  bool? _enabled;
  String? _failed;
  List<GlamaFilter> _attributes = const [];
  String _filter = 'all';
  final _pages = <GlamaPage>[];
  bool _loading = true;
  bool _loadingMore = false;
  String _term = '';
  String? _open; // the server whose detail is open
  final _details = <String, GlamaConnector>{};
  String? _busy;
  String? _message;
  final _added = <String>{};

  McpSignIn get _sign => widget.sign ?? McpSignIn(widget.service);

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final enabled = await widget.service.glamaEnabled();
      if (!mounted) return;
      setState(() => _enabled = enabled);
      if (!enabled) return;
      try {
        final attributes = await widget.service.glamaAttributes();
        if (mounted) setState(() => _attributes = attributes);
      } catch (_) {
        // Filters are an extra: the search stands alone.
      }
      await _run();
    } catch (e) {
      if (mounted) setState(() => _failed = mcpSignInMessage(e));
    }
  }

  List<String> get _filterAttributes => authFilters(_attributes)
      .firstWhere(
        (f) => f.id == _filter,
        orElse: () =>
            (id: 'all', label: appL10n.all, attributes: const <String>[]),
      )
      .attributes;

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _failed = null;
    });
    try {
      final page = await widget.service.glamaSearch(
        query: _term,
        attributes: _filterAttributes,
      );
      if (!mounted) return;
      setState(() {
        _pages
          ..clear()
          ..add(page);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = mcpSignInMessage(e);
        });
      }
    }
  }

  Future<void> _more() async {
    final last = _pages.isEmpty ? null : _pages.last;
    if (last == null || !last.hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.service.glamaSearch(
        query: _term,
        attributes: _filterAttributes,
        after: last.next,
      );
      if (mounted) setState(() => _pages.add(page));
    } catch (e) {
      if (mounted) setState(() => _message = mcpSignInMessage(e));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _typed(String raw) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final term = searchTerm(raw);
      if (term == _term) return;
      _term = term;
      unawaited(_run());
    });
  }

  Future<void> _toggle(GlamaConnector c) async {
    if (_open == c.key) {
      setState(() => _open = null);
      return;
    }
    setState(() => _open = c.key);
    if (_details.containsKey(c.key)) return;
    try {
      final detail = await widget.service.glamaGet(c.key);
      if (mounted) setState(() => _details[c.key] = detail);
    } catch (_) {
      // The row already says what it can.
    }
  }

  /// Adds the server, then signs the person in when it wants that. The
  /// sign-in window opens in this very tap, before anything is awaited.
  Future<void> _add(GlamaConnector c) async {
    setState(() {
      _busy = c.key;
      _message = null;
    });
    final window = c.auth == 'oauth2' ? OAuthWindow.open() : null;
    try {
      final res = await widget.service.mcpInstall(
        spaceId: widget.spaceId,
        key: c.key,
      );
      _added.add(c.key);
      widget.onInstalled();
      final next = res.next;
      if (!mounted) return;
      if (next.kind == 'oauth') {
        try {
          final out = await _sign.connect(
            context,
            botId: res.botId,
            spaceId: widget.spaceId,
            window: window,
          );
          if (!mounted) return;
          if (out.needsToken) {
            await connectMcpTool(
              context,
              widget.service,
              botId: res.botId,
              spaceId: widget.spaceId,
              name: res.name,
              credential: out.credential,
              startWithKey: true,
            );
          }
        } on McpNeedsClient {
          if (!mounted) return;
          // The provider registers no clients: the dialog asks for one.
          await connectMcpTool(
            context,
            widget.service,
            botId: res.botId,
            spaceId: widget.spaceId,
            name: res.name,
          );
        } catch (e) {
          if (mounted) {
            setState(
              () => _message =
                  '${res.name} was added, but signing in did not finish: ${mcpSignInMessage(e)}',
            );
          }
        }
      } else {
        window?.close();
        if (next.kind == 'token') {
          await connectMcpTool(
            context,
            widget.service,
            botId: res.botId,
            spaceId: widget.spaceId,
            name: res.name,
            credential: next.credential,
            startWithKey: true,
          );
        }
      }
      widget.onInstalled();
    } catch (e) {
      window?.close();
      if (mounted) setState(() => _message = mcpInstallFailure(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_enabled == null && _failed == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_enabled == false || (_enabled == null && _failed != null)) {
      return Text(
        _failed != null
            ? context.l10n.theMcpDirectoryCouldNotBe
            : context.l10n.theMcpDirectoryIsNotSet,
        style: TextStyle(color: scheme.onSurfaceVariant),
      );
    }
    final rows = mergePages(_pages);
    final filters = authFilters(_attributes);
    final last = _pages.isEmpty ? null : _pages.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _search,
          onChanged: _typed,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: context.l10n.searchApps,
            isDense: true,
          ),
        ),
        if (filters.length > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in filters)
                _FilterPill(
                  label: f.label,
                  selected: f.id == _filter,
                  onTap: () {
                    setState(() => _filter = f.id);
                    unawaited(_run());
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_failed != null)
          Row(
            children: [
              Expanded(
                child: Text(_failed!, style: TextStyle(color: scheme.error)),
              ),
              TextButton(onPressed: _run, child: Text(context.l10n.tryAgain)),
            ],
          )
        else if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              _term.isEmpty
                  ? context.l10n.nothingIsListedForThisFilter
                  : context.l10n.noMatchingAppsTryADifferent,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          )
        else
          for (final c in rows) _row(context, c),
        if (last != null && last.hasMore)
          Center(
            child: TextButton(
              onPressed: _loadingMore ? null : _more,
              child: _loadingMore
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.l10n.showMore),
            ),
          ),
        if (_message != null) ...[
          const SizedBox(height: 6),
          Text(_message!, style: TextStyle(color: scheme.error)),
        ],
        const SizedBox(height: 6),
        // Glama's licence: a visible credit on every screen that shows its data.
        Center(
          child: ExternalLink(url: glamaCredit.url, label: glamaCredit.text),
        ),
      ],
    );
  }

  Widget _tag(BuildContext context, String text, {bool warn = false}) {
    final scheme = Theme.of(context).colorScheme;
    final ink = warn ? scheme.error : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (warn ? scheme.error : scheme.onSurface).withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: ink)),
    );
  }

  Widget _row(BuildContext context, GlamaConnector c) {
    final scheme = Theme.of(context).colorScheme;
    final has = widget.installed.contains(c.key) || _added.contains(c.key);
    final open = _open == c.key;
    final detail = _details[c.key] ?? c;
    final tools = toolPreview(detail.tools);
    final action = _busy == c.key
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : has
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_rounded, size: 16, color: scheme.primary),
              const SizedBox(width: 4),
              Text(
                context.l10n.added2,
                style: TextStyle(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          )
        : FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _busy != null ? null : () => _add(c),
            child: Text(context.l10n.add2),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: ThemeChrome.cardFillColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: ThemeChrome.softCardCorners(context),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => _toggle(c),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: scheme.primary.withValues(
                            alpha: .14,
                          ),
                          foregroundImage: c.thumbnail.isEmpty
                              ? null
                              : NetworkImage(c.thumbnail),
                          child: Text(
                            c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (c.boosted) ...[
                                const SizedBox(width: 8),
                                Text(
                                  context.l10n.promoted,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        action,
                      ],
                    ),
                    if (c.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        c.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (c.toolCount > 0)
                          _tag(context, context.l10n.toolsCount(c.toolCount)),
                        if (authLabel(c.auth).isNotEmpty)
                          _tag(context, authLabel(c.auth)),
                        if (c.healthy == false)
                          _tag(context, appL10n.notAnsweringLately, warn: true),
                        ExternalLink(
                          url: c.glamaUrl,
                          label: context.l10n.viewOnGlama,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (open)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: .5),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authSentence(c.auth),
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                    if (tools.shown.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        context.l10n.whatItCanDo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      for (final t in tools.shown)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            '${t.label}${t.description.isEmpty ? '' : ' — ${t.description}'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (tools.more > 0)
                        Text(
                          context.l10n.andMore(tools.more),
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        if (c.qualityLabel.isNotEmpty)
                          Text(
                            context.l10n.toolQuality(c.qualityLabel),
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (detail.repository.isNotEmpty)
                          ExternalLink(
                            url: detail.repository,
                            label: context.l10n.source,
                          ),
                        if (detail.docs.isNotEmpty)
                          ExternalLink(
                            url: detail.docs,
                            label: context.l10n.docs,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One filter of the directory: a plain pill in the card fill, the chosen one
/// tinted with the accent. Drawn here (not a ChoiceChip) so Persian labels
/// get their full line height under every theme pack.
class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: .16)
          : ThemeChrome.cardFillColor(context),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? scheme.primary.withValues(alpha: .5)
              : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
