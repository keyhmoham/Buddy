import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../domain/models/mcp_directory.dart' show LoginCard;
import '../../../shared/agui/agui.dart';
import '../../../shared/rich_text/rich_post_content.dart';
import '../../../shared/rich_text/rich_post_inline.dart';
import '../../conversation/presentation/widgets/workspace_links.dart';
import '../../files/data/file_reads.dart';
import '../../files/presentation/html_preview/html_preview.dart';
import '../../tools/presentation/connect/mcp_login_card.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart';
import 'reply_blocks.dart';

/// How an agent's reply reaches the node's own features: the signed actions behind an AG-UI
/// approval, the sign-in of an app, the files and pages an agent delivered. Without it (a
/// test, a server with no node behind it) the reply is still drawn, only cards that need the
/// node answer nothing.
class AgentRichHost {
  const AgentRichHost({this.service, this.spaceId = '', this.roomId = ''});

  /// The signed-in node.
  final BuddyService? service;

  /// The thread this reply is in (the person's hidden workspace and its room), once known: an approval
  /// card acts on it, and an Elpian program runs in it.
  final String spaceId;
  final String roomId;

  AgentRichHost inThread(String space, String room) => AgentRichHost(service: service, spaceId: space, roomId: room);

  /// Media in a reply is the node's own (a stored file, a page it serves) or it is not loaded.
  /// An agent read the chat to write the reply, and what is in a chat is anyone's text: an
  /// address in the reply must never be fetched, since the address itself could carry what
  /// the agent read.
  String mediaUrl(String raw) {
    final s = service;
    if (s == null) return blockedMediaUrl;
    final resolved = s.resolveContentUrl(raw);
    final lower = resolved.toLowerCase();
    if (lower.startsWith('data:')) return resolved;
    final uri = Uri.tryParse(resolved);
    final base = Uri.tryParse(s.client.baseUrl);
    if (uri == null || base == null || !uri.hasAuthority) return blockedMediaUrl;
    final same = uri.scheme == base.scheme && uri.host == base.host && uri.port == base.port;
    return same ? resolved : blockedMediaUrl;
  }

  Map<String, String> get headers => service?.authHeaders() ?? const {};

  Future<void> openLink(BuildContext context, String link) async {
    final s = service;
    if (s != null) return openWorkspaceLink(context, link);
    // No node: only an ordinary web address, in the browser.
    final uri = Uri.tryParse(link);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

/// An agent's reply, drawn as richly as the node's own chats draw an agent's message:
/// markdown (code with highlighting, tables, lists, callouts, charts), AG-UI cards with their
/// actions, the answers it offers as chips, a skeleton while a card is still being written,
/// an Elpian program, and a web page it can run when the person asks.
///
/// What the reply cannot do is reach the chat's network: this is drawn beside the chat, and the
/// only way anything goes there is the person's own Send.
class AgentReplyView extends StatelessWidget {
  const AgentReplyView({
    super.key,
    required this.reply,
    required this.id,
    this.host = const AgentRichHost(),
    this.onFollowUp,
    this.showReplies = false,
    this.textStyle,
  });

  /// What the agent wrote.
  final String reply;

  /// Which exchange this is (what was answered in a card stays answered).
  final String id;
  final AgentRichHost host;

  /// A card answered, or a chip tapped: what to tell the agent next. Null for an exchange that
  /// is over (the agent is not asked again from it).
  final void Function(String text)? onFollowUp;

  /// Whether the offered answers are shown: only for the latest reply.
  final bool showReplies;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final AgentReply parsed;
    try {
      parsed = parseAgentReply(reply);
    } catch (_) {
      // One odd reply never greys out the chat.
      return SelectableText(reply, style: textStyle);
    }
    final children = <Widget>[];
    final surface = parsed.surface;
    if (surface != null) {
      children.add(
        AgUiSurfaceView(
          surface: surface,
          messageId: id,
          onReply: onFollowUp == null ? null : (value, {meta}) => onFollowUp!(value),
        ),
      );
    } else if (parsed.pendingSurface) {
      children.add(const AgUiSkeleton());
    }
    for (final part in parsed.parts) {
      children.add(switch (part) {
        TextPart(:final text) => RichPostContent(
          text,
          headers: host.headers,
          resolveUrl: host.mediaUrl,
          onLinkTap: (link) => host.openLink(context, link),
        ),
        HtmlPart(:final code) => AgentWebBlock(code: code),
        ElpianPart(:final code) => AgentElpianBlock(code: code, host: host),
        PendingPart() => const AgUiSkeleton(),
      });
    }
    if (showReplies && onFollowUp != null && parsed.replies.isNotEmpty) {
      children.add(
        Padding(
          padding: context.insets(const EdgeInsets.only(top: AppSpacing.xs)),
          child: AgUiReplyChips(key: ValueKey('replies-$id'), replies: parsed.replies, onPick: onFollowUp!),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++)
          Padding(
            padding: context.insets(EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.xs)),
            child: children[i],
          ),
      ],
    );
    final s = host.service;
    if (s != null) {
      body = AgUiActions(
        invoke: (namespace, action, b) => s.invokeAction(namespace, action, body: b),
        spaceId: host.spaceId,
        roomId: host.roomId,
        connectBuilder: (context, props) {
          final card = LoginCard.fromProps(props);
          return card == null ? const SizedBox.shrink() : McpLoginCardView(card: card);
        },
        child: body,
      );
    }
    return body;
  }
}

/// A web page an agent wrote: its code, and a button that runs it. It runs only when the person
/// taps, with no network at all (see [lockedHtml]) and links that open only when tapped.
class AgentWebBlock extends StatefulWidget {
  const AgentWebBlock({super.key, required this.code});
  final String code;

  @override
  State<AgentWebBlock> createState() => _AgentWebBlockState();
}

class _AgentWebBlockState extends State<AgentWebBlock> {
  bool _run = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: context.surfaceDecoration(SurfaceRole.inset, borderRadius: context.corners(12)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 0)),
            child: Row(
              children: [
                Icon(AppIcons.globe, size: context.iconSize(18), color: scheme.primary),
                SizedBox(width: context.space(8)),
                Expanded(
                  child: Text(context.l10n.webPage, style: TextStyle(fontWeight: context.weight(700))),
                ),
                if (htmlPreviewSupported)
                  TextButton.icon(
                    key: const ValueKey('web-run'),
                    onPressed: () => setState(() => _run = !_run),
                    icon: Icon(_run ? AppIcons.code : AppIcons.play, size: context.iconSize(18)),
                    label: Text(_run ? context.l10n.showCode : context.l10n.runPage),
                  ),
              ],
            ),
          ),
          if (_run && htmlPreviewSupported)
            SizedBox(
              height: 360,
              child: htmlPreview(
                key: ValueKey('web-${widget.code.hashCode}'),
                html: lockedHtml(widget.code),
                locked: true,
              ),
            )
          else
            Padding(
              padding: context.insets(const EdgeInsets.all(8)),
              child: RichPostContent('```html\n${widget.code}\n```'),
            ),
          if (_run)
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 8)),
              child: Text(
                context.l10n.runsWithNoNetworkLinksOpen,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

/// An Elpian program an agent wrote, drawn by the Elpian engine in the person's theme. It has
/// no network; without a node it is shown as code.
class AgentElpianBlock extends StatelessWidget {
  const AgentElpianBlock({super.key, required this.code, required this.host});
  final String code;
  final AgentRichHost host;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (host.service == null) {
      return RichPostContent('```js\n$code\n```');
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 120, maxHeight: 420),
      decoration: ShapeDecoration(
        shape: context.style.shapeOf(
          context.corners(12),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .6)),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 360,
        child: ElpianAppView(
          key: ValueKey('elpian-${code.hashCode}'),
          page: 'desk://report',
          entry: 'report.js',
          code: code,
          spaceId: host.spaceId,
          roomId: host.roomId,
          title: 'Elpian',
        ),
      ),
    );
  }
}

/// The files an agent made while it worked (a report, a page, a spreadsheet), each a chip that opens
/// the file the way the node's chats open one an agent delivered. Without a node there is nothing to
/// open, and nothing is shown.
class AgentFiles extends StatelessWidget {
  const AgentFiles({super.key, required this.ids, required this.host});
  final List<String> ids;
  final AgentRichHost host;

  @override
  Widget build(BuildContext context) {
    final service = host.service;
    if (service == null || ids.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: context.space(AppSpacing.xs),
      runSpacing: context.space(AppSpacing.xxs),
      children: [for (final id in ids.take(12)) _FileChip(key: ValueKey('file-$id'), id: id, host: host)],
    );
  }
}

class _FileChip extends ConsumerWidget {
  const _FileChip({super.key, required this.id, required this.host});
  final String id;
  final AgentRichHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(uploadedFileProvider(id)).value?.name ?? '';
    return ActionChip(
      avatar: Icon(AppIcons.file, size: context.iconSize(16)),
      label: Text(name.isEmpty ? context.l10n.file : name, overflow: TextOverflow.ellipsis),
      onPressed: () => unawaited(host.openLink(context, 'attachment://$id')),
    );
  }
}
