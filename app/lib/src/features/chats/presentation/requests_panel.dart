import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/soft_card.dart';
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
    return PanelScaffold(
      header: PanelHeader(
        title: context.l10n.requests,
        subtitle: context.l10n.questionsPeopleAndAgentsAreWaiting,
        onClose: () => Navigator.pop(context),
        actions: [
          RoundAction(
            icon: AppIcons.refreshCw,
            tooltip: context.l10n.refresh,
            onPressed: () => ref.invalidate(requestsProvider),
          ),
        ],
      ),
      body: switch (ref.watch(requestsProvider)) {
        AsyncValue(value: final requests?) when requests.isEmpty => PanelEmpty(
          icon: AppIcons.inbox,
          title: context.l10n.noOpenRequests,
          message: context.l10n.questionsPeopleAndAgentsAskYou,
        ),
        AsyncValue(value: final requests?) => ListView(
          padding: context.insets(const EdgeInsets.only(bottom: 28)),
          children: [
            ListCard(
              children: [for (final r in requests) _RequestRow(ask: r, onAnswer: () => _answer(context, ref, r))],
            ),
          ],
        ),
        AsyncError(:final error) => Center(
          child: SettingsError(errorText(error), onRetry: () => ref.invalidate(requestsProvider)),
        ),
        _ => const SkeletonList(),
      },
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.ask, required this.onAnswer});
  final Packet ask;
  final VoidCallback onAnswer;

  @override
  Widget build(BuildContext context) {
    final from = ask.fromId;
    final time = ask.repliedAt?.toLocal();
    return AppRow(
      title: from.isEmpty ? context.l10n.unknown : '@${from.length > 12 ? from.substring(0, 12) : from}',
      leading: AppAvatar(from, identity: HaloRingCache.person(from), size: 44),
      subtitle: Text(
        [ask.body.isEmpty ? context.l10n.noText : ask.body, if (time != null) clockOf(context, time)].join(' · '),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: AppRow.subtitleStyle(context),
      ),
      end: RowButton(label: context.l10n.answer3, onPressed: onAnswer),
      onTap: onAnswer,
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
    return AppFormFrame(
      title: context.l10n.answerTheQuestion,
      submit: context.l10n.reply,
      onSubmit: controller.text.trim().isEmpty ? null : () => Navigator.pop(context, controller.text.trim()),
      children: [
        SoftCard(child: Text(widget.ask.body, style: AppRow.subtitleStyle(context))),
        AppTextField(
          controller: controller,
          label: context.l10n.yourAnswer,
          lines: 3,
          maxLines: 8,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }
}
