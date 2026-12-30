import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/widgets/app_form.dart';
import '../../../domain/models/feed_post.dart';
import '../../../shared/rich_text/rich_post_preview.dart';

/// Asks before deleting a post; true when the user confirmed.
Future<bool> confirmDeletePost(BuildContext context) async {
  final ok = await askFirst(
    context,
    title: context.l10n.deleteThisPost,
    text: context.l10n.itDisappearsFromEveryFeedIt,
    action: context.l10n.delete2,
    danger: true,
  );
  return ok;
}

/// The plain text a post leaves the app as: who wrote it and what it says.
String postShareText(FeedPost post) {
  final who = post.isForward ? post.forwardName : post.name;
  final handle = post.isForward ? (post.forwardHandle.isEmpty ? '' : '@${post.forwardHandle}') : post.handle;
  final byline = [who, if (handle.isNotEmpty && handle != who) '($handle)'].join(' ');
  final text = markupPlainText(post.body);
  return appL10n.onTooti3(byline, text);
}

/// Opens the platform's share sheet (the share intent on Android, the
/// activity sheet on iOS and macOS, the Web Share API in browsers) with the
/// post's text. When sharing fails the text is copied instead.
Future<void> sharePostExternally(BuildContext context, FeedPost post) async {
  final text = postShareText(post);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  final messenger = context.messenger;
  try {
    // Where the platform has no share sheet, share_plus falls back to an
    // email draft; it only throws when it cannot do either.
    await SharePlus.instance.share(
      ShareParams(text: text, subject: context.l10n.aPostOnTooti, sharePositionOrigin: origin),
    );
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger(appL10n.sharingIsNotAvailableHereThe2);
  }
}
