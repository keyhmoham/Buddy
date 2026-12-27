import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/room_message.dart';
import '../../../shared/widgets/avatar.dart';
import 'requests.dart';

/// Opens the questions people and agents asked the caller and are waiting on
/// (the message namespace's asks), to answer them one by one.
Future<void> showRequestsPanel(BuildContext context) =>
    showFloatingPanel(context, const RequestsPanel(), maxWidth: 720);

class RequestsPanel extends ConsumerWidget {
  const RequestsPanel({super.key});

  Future<void> _answer(BuildContext context, WidgetRef ref, Packet ask) async {
    final body = await showAppForm<String>(context, _ReplyForm(ask: ask));
    if (body == null || !context.mounted) return;
    final (messenger, l10n) = (context.messenger, context.l10n);
    try {
      await ref.read(requestsProvider.notifier).answer(ask, body);
      messenger(l10n.answered);
    } catch (e) {
      messenger(inLanguage('Failed: $e', 'انجام نشد: $e'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final me = ref.watch(accountIdProvider);
    return PanelScaffold(
      compact: compact,
      header: PanelHeader(
        icon: AppIcons.circleQuestionMark,
        title: context.l10n.requests,
        subtitle: context.l10n.questionsPeopleAndAgentsAreWaiting,
        onClose: () => Navigator.pop(context),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: () => ref.invalidate(requestsProvider),
            icon: const Icon(AppIcons.refreshCw),
          ),
        ],
      ),
      body: switch (ref.watch(requestsProvider)) {
        AsyncValue(value: final requests?) when requests.isEmpty => PanelEmpty(
          icon: AppIcons.inbox,
          title: context.l10n.noOpenRequests,
          message: context.l10n.questionsPeopleAndAgentsAskYou,
        ),
        AsyncValue(value: final requests?) => ListView.separated(
          padding: context.insets(const EdgeInsets.only(bottom: 28)),
          itemCount: requests.length,
          separatorBuilder: (_, _) => SizedBox(height: context.space(8)),
          itemBuilder: (context, i) => _PacketCard(
            packet: requests[i],
            incoming: requests[i].toId == me,
            needsAnswer: true,
            onAnswer: () => _answer(context, ref, requests[i]),
          ),
        ),
        AsyncError(:final error) => Center(
          child: Text(
            '$error',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
        _ => const SkeletonList(),
      },
    );
  }
}

class _PacketCard extends StatelessWidget {
  const _PacketCard({required this.packet, required this.incoming, required this.needsAnswer, this.onAnswer});

  final Packet packet;
  final bool incoming;
  final bool needsAnswer;
  final VoidCallback? onAnswer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final peer = incoming ? packet.fromId : packet.toId;
    final (label, color, icon) = packet.isAsk
        ? (appL10n.data('Question'), AppColors.primaryOf(context), AppIcons.circleQuestionMark)
        : packet.isAnswered
        ? (appL10n.data('Answered'), AppColors.successOf(context), AppIcons.circleCheck)
        : packet.isRequested
        ? (appL10n.data('Requested'), AppColors.warningOf(context), AppIcons.hourglass)
        : (appL10n.data('Message'), scheme.onSurfaceVariant, AppIcons.chat);
    final time = packet.repliedAt?.toLocal();
    final name = peer.isEmpty
        ? 'unknown'
        : peer.length > 12
        ? peer.substring(0, 12)
        : peer;
    return Material(
      color: needsAnswer ? ThemeRoles.selectedFill(context) : context.surfaceColor(SurfaceRole.card),
      shape: context.style.shape(
        AppShape.innerOf(context),
        side: needsAnswer
            ? BorderSide(color: scheme.primary.withValues(alpha: .22))
            : context.surfaceEdge(SurfaceRole.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAnswer,
        child: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(14, 14, 14, 14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppAvatar(peer, identity: HaloRingCache.person(peer)),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      padding: context.insets(const EdgeInsets.all(3)),
                      decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
                      child: Icon(
                        incoming ? AppIcons.arrowDownLeft : AppIcons.arrowUpRight,
                        size: context.iconSize(12),
                        color: incoming ? AppColors.cyanOf(context) : scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(width: context.space(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${incoming ? 'From' : 'To'} @$name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
                          ),
                        ),
                        SizedBox(width: context.space(8)),
                        Container(
                          padding: context.insets(const EdgeInsets.symmetric(horizontal: 8, vertical: 3)),
                          decoration: ShapeDecoration(
                            color: color.withValues(alpha: .15),
                            shape: context.style.shapeOf(context.corners(999)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: context.iconSize(12), color: color),
                              SizedBox(width: context.space(4)),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: context.text.small,
                                  fontWeight: context.weight(700),
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (time != null)
                          Text(
                            clockOf(context, time),
                            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                    SizedBox(height: context.space(6)),
                    Text(
                      packet.body.isEmpty ? context.l10n.noText : packet.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.body, height: 1.4, color: scheme.onSurfaceVariant),
                    ),
                    if (onAnswer != null) ...[
                      SizedBox(height: context.space(10)),
                      FilledButton.tonalIcon(
                        onPressed: onAnswer,
                        icon: Icon(AppIcons.reply, size: context.iconSize(18)),
                        label: Text(context.l10n.answer3),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyForm extends StatefulWidget {
  const _ReplyForm({required this.ask});
  final Packet ask;
  @override
  State<_ReplyForm> createState() => _ReplyFormState();
}

class _ReplyFormState extends State<_ReplyForm> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppFormFrame(
      icon: AppIcons.reply,
      title: context.l10n.answerTheQuestion,
      submit: context.l10n.reply,
      onSubmit: controller.text.trim().isEmpty ? null : () => Navigator.pop(context, controller.text.trim()),
      children: [
        Container(
          width: double.infinity,
          padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 14, 12)),
          decoration: context.surfaceDecoration(SurfaceRole.card, radius: AppShape.control),
          child: Text(
            widget.ask.body,
            style: TextStyle(fontSize: context.text.body, height: 1.4, color: scheme.onSurfaceVariant),
          ),
        ),
        TextField(
          controller: controller,
          minLines: 3,
          maxLines: 8,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.l10n.yourAnswer, alignLabelWithHint: true),
        ),
      ],
    );
  }
}
