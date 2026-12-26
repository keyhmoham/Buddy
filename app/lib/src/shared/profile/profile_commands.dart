import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/context_extensions.dart';
import '../../design/tokens/app_icons.dart';
import 'profile_view.dart';

/// What profiles offer in common, named and drawn in one place. A null [onTap]
/// shows it as not possible now.
abstract final class ProfileCommands {
  static ProfileCommand message(BuildContext context, VoidCallback? onTap) =>
      ProfileCommand(
        id: 'profile-message',
        icon: AppIcons.chat,
        label: inlineText(context, 'Message', 'پیام'),
        onTap: _plain(onTap),
      );

  /// Searches what was written there.
  static ProfileCommand search(BuildContext context, VoidCallback? onTap) =>
      ProfileCommand(
        id: 'profile-search',
        icon: AppIcons.search,
        label: inlineText(context, 'Search', 'جستجو'),
        onTap: _plain(onTap),
      );

  static ProfileCommand mute(
    BuildContext context, {
    required bool muted,
    required VoidCallback? onTap,
  }) => ProfileCommand(
    id: 'profile-mute',
    icon: muted ? AppIcons.bell : AppIcons.bellOff,
    label: muted
        ? inlineText(context, 'Unmute', 'صدادار')
        : inlineText(context, 'Mute', 'بی‌صدا'),
    onTap: _plain(onTap),
  );

  static ProfileCommand pin(
    BuildContext context, {
    required bool pinned,
    required VoidCallback? onTap,
  }) => ProfileCommand(
    id: 'profile-pin',
    icon: pinned ? AppIcons.pinFilled : AppIcons.pin,
    label: pinned ? context.l10n.unpinChat : context.l10n.pinChat,
    onTap: _plain(onTap),
  );

  static ProfileCommand edit(BuildContext context, VoidCallback? onTap) =>
      ProfileCommand(
        id: 'profile-edit',
        icon: AppIcons.pencil,
        label: context.l10n.edit,
        onTap: _plain(onTap),
      );

  static ProfileCommand addPeople(BuildContext context, VoidCallback? onTap) =>
      ProfileCommand(
        id: 'profile-add',
        icon: AppIcons.userRoundPlus,
        label: context.l10n.addPeople,
        onTap: _plain(onTap),
      );

  /// Becomes part of it, or already is ([done]).
  static ProfileCommand join(
    BuildContext context, {
    required String label,
    required bool done,
    required VoidCallback? onTap,
  }) => ProfileCommand(
    id: 'profile-action',
    icon: done ? AppIcons.check : AppIcons.plus,
    label: label,
    onTap: _plain(onTap),
  );

  static ProfileCommand copyName(BuildContext context, String handle) =>
      ProfileCommand(
        id: 'profile-copy-name',
        icon: AppIcons.copy,
        label: inlineText(context, 'Copy username', 'کپی نام کاربری'),
        onTap: (context) async {
          await Clipboard.setData(ClipboardData(text: '@$handle'));
          if (context.mounted) context.showMessage(context.l10n.copied);
        },
      );

  /// Shares [text] through the platform's sheet, or copies it where there is
  /// none.
  static ProfileCommand share(
    BuildContext context,
    String text, {
    String about = '',
  }) => ProfileCommand(
    id: 'profile-share',
    icon: AppIcons.share,
    label: context.l10n.share,
    onTap: (context) => unawaited(_share(context, text, about)),
  );

  static Future<void> _share(
    BuildContext context,
    String text,
    String about,
  ) async {
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: about.isEmpty ? text : '$text\n\n$about',
          subject: text,
          sharePositionOrigin: box != null && box.hasSize
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        context.showMessage(context.l10n.sharingIsNotAvailableHereThe);
      }
    }
  }

  static void Function(BuildContext)? _plain(VoidCallback? onTap) =>
      onTap == null ? null : (_) => onTap();
}
