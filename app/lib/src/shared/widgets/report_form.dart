import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/context_extensions.dart';
import '../../core/utils/error_text.dart';
import '../../data/providers.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_form.dart';
import '../../design/widgets/app_text_field.dart';
import '../../design/widgets/settings_kit.dart';

/// A report: why, and what the person added.
typedef Report = ({String reason, String note});

/// Why something can be reported, as the server names it.
const _reportReasons = [
  ('spam', 'Spam', 'Ads, repeated posts or misleading links', AppIcons.megaphone),
  ('scam', 'Scam or fraud', 'Fake offers, phishing or pump-and-dump', AppIcons.shieldAlert),
  ('harassment', 'Harassment', 'Targets or bullies someone', AppIcons.speech),
  ('abuse', 'Hate or abuse', 'Hateful, violent or threatening', AppIcons.circleAlert),
  ('inappropriate', 'Inappropriate', 'Sexual, graphic or otherwise unsuitable', AppIcons.eyeOff),
  ('other', 'Something else', 'Tell the admins what is wrong', AppIcons.moreHorizontal),
];

/// The words of [reason], for whoever reads the report.
String reportReasonTitle(BuildContext context, Object? reason) {
  final known = _reportReasons.where((r) => r.$1 == reason).firstOrNull;
  return context.l10n.dataLoose(known?.$2 ?? 'Other');
}

List<AppChoice<String>> _reasons(BuildContext context, {required bool post}) => [
  for (final (reason, title, hint, icon) in _reportReasons)
    // Chats do not take that reason.
    if (post || reason != 'abuse')
      AppChoice(reason, context.l10n.data(title), icon: icon, hint: context.l10n.data(hint)),
];

/// Asks why a post or a comment is reported; null when it was called off.
Future<Report?> askPostReport(BuildContext context) => _ask(
  context,
  title: context.l10n.reportPost,
  text: context.l10n.theNodeSAdminsReviewEvery,
  reasons: _reasons(context, post: true),
);

Future<Report?> _ask(
  BuildContext context, {
  required String title,
  required String text,
  required List<AppChoice<String>> reasons,
}) => showAppForm<Report>(context, _ReportForm(title: title, text: text, reasons: reasons), maxWidth: 460);

/// Asks why a message (or a whole chat, when [messageId] is empty) is being
/// reported and sends the report to the node's admins. Returns whether a
/// report was sent. Direct chats use [peer] → `users.dm_report`.
Future<bool> reportToAdmins(
  BuildContext context, {
  String spaceId = '',
  String roomId = '',
  String peer = '',
  String messageId = '',
}) async {
  final service = context.read(tootiServiceProvider);
  final chat = messageId.isEmpty;
  final result = await _ask(
    context,
    title: chat ? context.l10n.reportThisChat : context.l10n.reportThisMessage,
    text: chat ? context.l10n.theNodeSAdminsWillSee : context.l10n.theNodeSAdminsWillSee2,
    reasons: _reasons(context, post: false),
  );
  if (result == null || !context.mounted) return false;
  try {
    if (peer.isNotEmpty) {
      await service.reportDirect(peer, messageId: messageId, reason: result.reason, note: result.note);
    } else {
      await service.reportChat(spaceId, roomId, messageId: messageId, reason: result.reason, note: result.note);
    }
    if (context.mounted) {
      context.showMessage(context.l10n.reportedTheAdminsWillTakeA);
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      context.showMessage(context.l10n.couldNotReport(errorText(e)));
    }
    return false;
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.title, required this.text, required this.reasons});
  final String title, text;
  final List<AppChoice<String>> reasons;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _note = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: widget.title,
    subtitle: widget.text,
    destructive: true,
    submit: context.l10n.report,
    onSubmit: _reason == null ? null : () => Navigator.pop(context, (reason: _reason!, note: _note.text.trim())),
    children: [
      AppChoiceList(choices: widget.reasons, value: _reason, onChanged: (v) => setState(() => _reason = v)),
      AppTextField(
        controller: _note,
        label: context.l10n.detailsOptional,
        hint: context.l10n.anythingThatHelpsTheAdminsDecide,
        lines: 2,
        maxLength: 1000,
        capitals: TextCapitalization.sentences,
      ),
    ],
  );
}
