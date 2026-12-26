import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/post.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../assistant/presentation/assistant_common.dart';
import '../../assistant/presentation/tasks_panel.dart';
import '../../messengers/presentation/found/found_actions.dart';
import '../../messengers/presentation/found/found_sheets.dart';
import '../../messengers/presentation/found/network_results.dart';
import '../../messengers/presentation/found/network_search.dart';
import '../../messengers/presentation/row_avatar.dart';
import '../../workspace/presentation/workspace_entry.dart' as entry;
import 'explore_market.dart' as store;
import 'explore_search.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';

class ExploreSection {
  const ExploreSection(this.title, this.answers, {this.tab, this.kinds = const []});
  final String title;
  final List<Answer> answers;

  /// The tab that has all of them.
  final ExploreScope? tab;

  /// What its messengers' answers are of, for their next pages and allowances.
  final List<String> kinds;
}

/// The way to ask Buddy the same words.
class AskRow extends StatelessWidget {
  const AskRow({required this.query, required this.onAsk});
  final String query;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 4)),
      child: Material(
        color: p.ask,
        shape: context.style.shapeOf(context.corners(AppShape.control)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('explore-ask-row'),
          onTap: () => onAsk(query),
          child: SizedBox(
            height: context.metrics.field,
            child: Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 14)),
              child: Row(
                children: [
                  Icon(AppIcons.spark, size: context.iconSize(20), color: p.onSoft),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Text(
                      inlineText(
                        context,
                        'Ask Buddy: “${isolated(query)}”',
                        'از بادی بپرسید: «${isolated(query)}»',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.body,
                        fontWeight: context.weight(600),
                        color: p.onSoft,
                      ),
                    ),
                  ),
                  Icon(AppIcons.chevronForward, size: context.iconSize(16), color: p.onSoft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sends the words to the messengers. Until this, or Search on the keyboard,
/// they stay on the device.
class SearchNetworksRow extends StatelessWidget {
  const SearchNetworksRow({
    required this.query,
    required this.search,
    required this.dependencies,
  });
  final String query;
  final NetworkSearch search;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    final on = [
      for (final s in search.sourcesOf(search.kinds))
        if (search.isOn(s)) s,
    ];
    return ListCard(
      children: [
        AppRow(
          key: const ValueKey('explore-search-networks'),
          leading: const IconTile(AppIcons.search),
          title: inlineText(
            context,
            'Search your messengers for “${isolated(query)}”',
            'جستجوی «${isolated(query)}» در پیام‌رسان‌ها',
          ),
          subtitle: Text(
            on.isEmpty
                ? inlineText(
                    context,
                    'None is chosen. Tap to choose.',
                    'هیچ‌کدام انتخاب نشده. برای انتخاب بزنید.',
                  )
                : sourcesLine(context, on),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppRow.subtitleStyle(context),
          ),
          end: const RowArrow(),
          onTap: on.isEmpty
              ? () => unawaited(
                  showAppSheet<void>(
                    context,
                    SourcesSheet(search: search, dependencies: dependencies),
                  ),
                )
              : search.submit,
        ),
      ],
    );
  }
}

/// A message this device keeps. Finding it sent nothing anywhere.
class KeptRow extends StatelessWidget {
  const KeptRow({
    required this.kept,
    required this.actions,
    required this.query,
  });
  final KeptMessage kept;
  final FoundActions actions;
  final String query;

  @override
  Widget build(BuildContext context) {
    final repo = actions.search.repo;
    final chat = repo.chat(kept.chatId);
    if (chat == null) return const SizedBox.shrink();
    final m = kept.message;
    final by = m.sender.me
        ? inlineText(context, 'You', 'شما')
        : (chat.kind == 'dm' ? '' : m.sender.name);
    final text = m.body.isEmpty
        ? (m.media?.name ?? '')
        : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' ');
    return AppRow(
      onTap: () => unawaited(actions.openKept(context, kept)),
      leading: RowAvatar(
        name: chat.title,
        url: chat.avatar.isEmpty ? null : repo.api.mediaUrlNow(chat.avatar),
        network: chat.platform,
      ),
      title: chat.title,
      titleDirection: textDirectionOf(chat.title),
      titleSpan: markedSpan(context, chat.title, query),
      subtitle: SizedBox(
        width: double.infinity,
        child: markedText(
          context,
          by.isEmpty ? text : '$by: $text',
          query,
          maxLines: 1,
          style: AppRow.subtitleStyle(context),
        ),
      ),
      time: foundWhen(context, m.ts),
    );
  }
}

/// One of Buddy's own answers.
class HitRow extends StatefulWidget {
  const HitRow({
    required this.hit,
    required this.query,
    required this.dependencies,
    required this.controller,
    this.onOpenSpace,
  });

  final ExploreHit hit;
  final String query;
  final AppDependencies dependencies;
  final ExploreSearchController controller;
  final ValueChanged<String>? onOpenSpace;

  @override
  State<HitRow> createState() => _HitRowState();
}

class _HitRowState extends State<HitRow> {
  ExploreHit get hit => widget.hit;
  AppDependencies get dependencies => widget.dependencies;
  ExploreSearchController get controller => widget.controller;
  bool _acting = false;

  MarketListing? get _listing =>
      hit.payload is MarketListing ? hit.payload as MarketListing : null;

  bool get _installed =>
      _listing != null && controller.installedBotIds.contains(_listing!.botId);

  bool get _suggested => switch (hit.payload) {
    {'task': {'status': 'suggested'}} => true,
    _ => false,
  };

  Future<void> _entity(String section) => entry.showExploreEntity(
    context,
    dependencies,
    section: section,
    title: hit.title,
    id: hit.id,
  );

  Future<void> _open() async {
    final p = hit.payload;
    switch (hit.kind) {
      case HitKind.chats:
        if (p is ChatSummary) await AppRoutes.current.openChat(context, dependencies, p);
      case HitKind.posts:
        if (p is SocialPost) {
          await entry.showExplorePost(context, dependencies, p);
        }
      case HitKind.people:
        await _entity('Users');
      case HitKind.spaces:
        final open = widget.onOpenSpace;
        if (p is Map && p['member'] != false && open != null) {
          open(hit.title);
        } else {
          await _entity('Spaces');
        }
      case HitKind.agents:
        await _entity('Agents');
      case HitKind.apps:
        await _entity('Apps');
      case HitKind.themes:
        await _act();
      case HitKind.tasks:
        await showTasksPanel(context, dependencies);
        await controller.today.load();
    }
  }

  /// What the row's button does.
  Future<void> _act() async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      final listing = _listing;
      switch (hit.kind) {
        case HitKind.agents || HitKind.apps when listing != null:
          if (await store.addListing(context, dependencies, listing)) {
            controller.markInstalled(listing.botId);
          }
        case HitKind.themes when listing != null:
          await store.applyListingTheme(context, dependencies, listing);
        case HitKind.tasks:
          final out = await runAction(
            context,
            dependencies,
            'proactive',
            'task_start',
            {'id': hit.id},
          );
          if (out != null) {
            await controller.today.load();
            await controller.reload();
          }
        default:
          break;
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  String? _action(BuildContext context) => switch (hit.kind) {
    HitKind.agents || HitKind.apps when !_installed => inlineText(
      context,
      'Get',
      'دریافت',
    ),
    HitKind.themes => inlineText(context, 'Apply', 'اعمال'),
    HitKind.tasks when _suggested => context.l10n.start,
    _ => null,
  };

  Widget _leading(BuildContext context) {
    final size = context.metrics.avatar;
    final hit = this.hit;
    final payload = hit.payload;
    return switch (hit.kind) {
      HitKind.agents || HitKind.apps => BotAvatar.fromFields(
        id: hit.id.isEmpty ? hit.title : hit.id,
        name: hit.title,
        kind: hit.kind == HitKind.apps ? 'tool' : 'agent',
        avatar: hit.avatar,
        size: size),
      HitKind.tasks => const IconTile(AppIcons.check, warning: true),
      HitKind.themes => const IconTile(AppIcons.palette),
      HitKind.chats when payload is ChatSummary => WithNetwork(
        network: payload.network,
        child: ChatAvatar(chat: payload, size: size),
      ),
      _ => AppAvatar(hit.title, avatar: hit.avatar),
    };
  }

  @override
  Widget build(BuildContext context) {
    final action = _action(context);
    final chat = hit.payload is ChatSummary
        ? hit.payload! as ChatSummary
        : null;
    return AppRow(
      onTap: () => unawaited(_open()),
      leading: _leading(context),
      title: hit.title,
      titleDirection: textDirectionOf(hit.title),
      titleSpan: hit.kind == HitKind.posts
          ? null
          : markedSpan(context, hit.title, widget.query),
      subtitle: hit.subtitle.isEmpty
          ? null
          : SizedBox(
              width: double.infinity,
              child: hit.kind == HitKind.posts
                  ? markedText(
                      context,
                      hit.subtitle,
                      widget.query,
                      maxLines: 1,
                      style: AppRow.subtitleStyle(context),
                    )
                  : Text(
                      hit.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: textDirectionOf(hit.subtitle),
                      textAlign: Directionality.of(context) == TextDirection.rtl
                          ? TextAlign.right
                          : TextAlign.left,
                      style: AppRow.subtitleStyle(context),
                    ),
            ),
      time: hit.at == null
          ? ''
          : foundWhen(context, hit.at!.millisecondsSinceEpoch),
      count: chat?.unread ?? 0,
      end: action == null
          ? null
          : RowButton(
              label: action,
              busy: _acting,
              onPressed: () => unawaited(_act()),
            ),
    );
  }
}

/// One answer as the page lists it, from Buddy ([ExploreHit]), from a messenger
/// ([FoundAt]) or from the messages this device keeps ([KeptMessage]).
typedef Answer = Object;
