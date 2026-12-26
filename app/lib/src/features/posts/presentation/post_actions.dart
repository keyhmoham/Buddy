import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../domain/models/feed_post.dart';
import '../../../shared/rich_text/rich_post_parser.dart';

/// Asks before deleting a post; true when the user confirmed.
Future<bool> confirmDeletePost(BuildContext context) async {
  final ok = await showAppDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(AppIcons.trash2),
      title: Text(context.l10n.deleteThisPost),
      content: Text(
        context.l10n.itDisappearsFromEveryFeedIt,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ThemeChrome.glassFill(
              context,
              Theme.of(context).colorScheme.error,
              ink: Theme.of(context).colorScheme.onError,
            ),
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.l10n.delete2),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Why a post can be reported, as the server names them, with what each
/// means to the reader.
const postReportReasons = [
  (
    'spam',
    'Spam',
    'Ads, repeated posts or misleading links',
    AppIcons.megaphone,
  ),
  (
    'scam',
    'Scam or fraud',
    'Fake offers, phishing or pump-and-dump',
    AppIcons.shieldAlert,
  ),
  (
    'harassment',
    'Harassment',
    'Targets or bullies someone',
    AppIcons.speech,
  ),
  (
    'abuse',
    'Hate or abuse',
    'Hateful, violent or threatening',
    AppIcons.circleAlert,
  ),
  (
    'inappropriate',
    'Inappropriate',
    'Sexual, graphic or otherwise unsuitable',
    AppIcons.eyeOff,
  ),
  (
    'other',
    'Something else',
    'Tell the admins what is wrong',
    AppIcons.moreHorizontal,
  ),
];

/// Asks why a post is being reported; null when the user cancelled.
Future<({String reason, String note})?> showReportPostDialog(
  BuildContext context,
) => showAppDialog<({String reason, String note})>(
  context: context,
  builder: (_) => const _ReportPostDialog(),
);

class _ReportPostDialog extends StatefulWidget {
  const _ReportPostDialog();
  @override
  State<_ReportPostDialog> createState() => _ReportPostDialogState();
}

class _ReportPostDialogState extends State<_ReportPostDialog> {
  String? _reason;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(AppIcons.flag, color: scheme.error),
      title: Text(context.l10n.reportPost),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.l10n.theNodeSAdminsReviewEvery,
                style: TextStyle(
                  fontSize: AppText.label,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              for (final (key, title, hint, icon) in postReportReasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: _reason == key
                        ? scheme.errorContainer.withValues(alpha: .55)
                        : context.surfaceColor(SurfaceRole.card),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: _reason == key
                          ? BorderSide(color: scheme.error)
                          : context.surfaceEdge(SurfaceRole.card),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _reason = key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: 20,
                              color: _reason == key
                                  ? scheme.error
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.data(title),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    context.l10n.data(hint),
                                    style: TextStyle(
                                      fontSize: AppText.small,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_reason == key)
                              Icon(
                                AppIcons.circleCheck,
                                size: 20,
                                color: scheme.error,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              TextField(
                controller: _note,
                maxLines: 3,
                minLines: 1,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: context.l10n.detailsOptional,
                  hintText: context.l10n.anythingThatHelpsTheAdminsDecide,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: ThemeChrome.glassFill(
              context,
              scheme.error,
              ink: scheme.onError,
            ),
            foregroundColor: scheme.onError,
          ),
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(context, (
                  reason: _reason!,
                  note: _note.text.trim(),
                )),
          icon: const Icon(AppIcons.send, size: 18),
          label: Text(context.l10n.report),
        ),
      ],
    );
  }
}

/// The plain text a post leaves the app as: who wrote it and what it says.
String postShareText(FeedPost post) {
  final who = post.isForward ? post.forwardName : post.name;
  final handle = post.isForward
      ? (post.forwardHandle.isEmpty ? '' : '@${post.forwardHandle}')
      : post.handle;
  final byline = [
    who,
    if (handle.isNotEmpty && handle != who) '($handle)',
  ].join(' ');
  final text = markupPlainText(post.body);
  return appL10n.onBuddy3(byline, text);
}

/// Opens the platform's share sheet (the share intent on Android, the
/// activity sheet on iOS and macOS, the Web Share API in browsers) with the
/// post's text. When sharing fails the text is copied instead.
Future<void> sharePostExternally(BuildContext context, FeedPost post) async {
  final text = postShareText(post);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    // Where the platform has no share sheet, share_plus falls back to an
    // email draft; it only throws when it cannot do either.
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: context.l10n.aPostOnBuddy,
        sharePositionOrigin: origin,
      ),
    );
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      SnackBar(
        content: Text(context.l10n.sharingIsNotAvailableHereThe2),
      ),
    );
  }
}
