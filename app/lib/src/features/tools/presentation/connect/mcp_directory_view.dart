import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/sky_ui.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../data/app_catalog.dart';
import 'add_app.dart';
import 'mcp_connect_form.dart';
import 'mcp_server_sheet.dart';
import 'mcp_sign_in.dart';
import 'oauth_window.dart';

/// Why adding a server failed, in words a person can act on.
String mcpInstallFailure(Object error) {
  final text = errorText(error);
  if (RegExp(r'could not be reached|having trouble|not answering', caseSensitive: false).hasMatch(text)) {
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
  final String url, label;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final uri = Uri.tryParse(url);
        if (uri != null && uri.hasScheme) {
          unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
        }
      },
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
        child: Text(
          label,
          style: TextStyle(fontSize: context.text.small, color: context.palette.accentText),
        ),
      ),
    ),
  );
}

/// Browse the Glama directory of MCP servers and add one to a space with one
/// tap. The node reads the directory; the person signs in at the app's own
/// website (or pastes its key) and the connection is theirs, in every space.
class McpDirectoryView extends ConsumerStatefulWidget {
  const McpDirectoryView({
    super.key,
    required this.spaceId,
    required this.installed,
    required this.onInstalled,
    this.words = '',
    this.sign,
  });
  final String spaceId;

  /// What to look for; all of it when empty.
  final String words;

  /// Keys of the directory servers this space already has.
  final Set<String> installed;

  /// A server was added (or connected): the space's lists are read again.
  final VoidCallback onInstalled;

  /// Replaces the sign-in flow (tests).
  final McpSignIn? sign;

  @override
  ConsumerState<McpDirectoryView> createState() => _McpDirectoryViewState();
}

class _McpDirectoryViewState extends ConsumerState<McpDirectoryView> {
  String _filter = 'all';
  String? _busy;

  /// Why a server was not added, or not signed in to, said on its row.
  final _problems = <String, String>{};
  final _added = <String>{};

  McpSignIn get _sign => widget.sign ?? McpSignIn(ref.read(buddyServiceProvider));

  bool _has(GlamaConnector c) => widget.installed.contains(c.key) || _added.contains(c.key);

  Future<void> _open(GlamaConnector c) async {
    if (await showDirectoryServer(context, c, added: _has(c)) && mounted) await _add(c);
  }

  /// Adds the server, then signs the person in when it wants that. The
  /// sign-in window opens in this very tap, before anything is awaited.
  Future<void> _add(GlamaConnector c) async {
    setState(() {
      _busy = c.key;
      _problems.remove(c.key);
    });
    final window = c.auth == 'oauth2' ? OAuthWindow.open() : null;
    try {
      final res = await ref.read(buddyServiceProvider).mcpInstall(spaceId: widget.spaceId, key: c.key);
      _added.add(c.key);
      widget.onInstalled();
      final next = res.next;
      if (!mounted) return;
      if (next.kind == 'oauth') {
        try {
          final out = await _sign.connect(context, botId: res.botId, spaceId: widget.spaceId, window: window);
          if (!mounted) return;
          if (out.needsToken) {
            await connectMcpTool(
              context,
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
          await connectMcpTool(context, botId: res.botId, spaceId: widget.spaceId, name: res.name);
        } catch (e) {
          if (mounted) {
            setState(
              () => _problems[c.key] = inLanguage(
                '${res.name} was added, but signing in did not finish: ${mcpSignInMessage(e)}',
                '${res.name} افزوده شد، ولی ورود کامل نشد: ${mcpSignInMessage(e)}',
              ),
            );
          }
        }
      } else {
        window?.close();
        if (next.kind == 'token') {
          await connectMcpTool(
            context,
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
      if (mounted) setState(() => _problems[c.key] = mcpInstallFailure(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final directory = ref.watch(directoryFiltersProvider);
    final attributes = directory.value;
    // A node without the directory offers its own apps and an address.
    if (attributes == null && !directory.isLoading && !directory.hasError) return const SizedBox.shrink();
    final filters = authFilters(attributes ?? const []);
    final asked = directoryProvider((words: widget.words, filter: _filter));
    final found = attributes == null ? null : ref.watch(asked);
    final pages = found?.value;
    final rows = mergePages(pages?.items ?? const []);
    final failed = directory.error ?? found?.error ?? pages?.moreError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l10n.fromTheDirectory),
        if (filters.length > 1) ...[
          SegmentedTabBar(
            compact: true,
            labels: [for (final f in filters) f.label],
            selectedIndex: filters.indexWhere((f) => f.id == _filter),
            onTap: (i) => setState(() => _filter = filters[i].id),
          ),
          SizedBox(height: context.space(8)),
        ],
        if (rows.isNotEmpty)
          ListCard(children: [for (final c in rows) _row(context, c)])
        else if (directory.isLoading || (found?.isLoading ?? false))
          const SkeletonList(itemCount: 4, padding: EdgeInsets.zero)
        else if (failed == null)
          SettingsEmpty(
            icon: AppIcons.search,
            title: widget.words.isEmpty ? l10n.nothingIsListedForThisFilter : l10n.noMatchingAppsTryADifferent,
          ),
        if (failed != null)
          SettingsError(
            directory.hasError ? l10n.theMcpDirectoryCouldNotBe : mcpSignInMessage(failed),
            onRetry: () => ref
              ..invalidate(directoryFiltersProvider)
              ..invalidate(asked),
          ),
        if (pages != null && pages.hasMore) ...[
          SizedBox(height: context.space(8)),
          WideButton(label: l10n.showMore, onPressed: pages.loadingMore ? null : ref.read(asked.notifier).more),
        ],
        // Glama's licence: a visible credit on every screen that shows its data.
        if (attributes != null)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 4)),
            child: Center(
              child: ExternalLink(url: glamaCredit.url, label: glamaCredit.text),
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, GlamaConnector c) => AppToAdd(
    name: c.name,
    picture: DirectoryPicture(c),
    mark: c.boosted ? SoftMetaChip(label: context.l10n.promoted) : null,
    about: c.description,
    // Glama's licence: a link to each server's listing.
    below: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: c.summary),
          if (c.summary.isNotEmpty) const TextSpan(text: ' · '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: ExternalLink(url: c.glamaUrl, label: context.l10n.viewOnGlama),
          ),
        ],
      ),
      style: AppRow.subtitleStyle(context).copyWith(fontSize: context.text.small),
    ),
    problem: _problems[c.key] ?? '',
    busy: _busy == c.key,
    added: _has(c),
    onAdd: _busy == null ? () => _add(c) : null,
    onTap: () => _open(c),
  );
}
