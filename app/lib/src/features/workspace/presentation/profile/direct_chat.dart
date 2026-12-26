import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../domain/models/chat_summary.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_model.dart';
import '../../../../shared/profile/profile_page.dart';

/// Opens (or starts) the direct chat with [peer], a person or an agent, in
/// place of their profile: over whatever the profile was opened from.
Future<void> messageFromProfile(
  BuildContext context,
  ProfileModel model,
  AppDependencies dependencies,
  String peer,
) async {
  final pages = Navigator.of(context);
  // The navigator outlives the profile's own page.
  final host = Navigator.of(context, rootNavigator: true).context;
  final l10n = context.l10n;
  ChatSummary? chat;
  await context.change(model, () async {
    chat = await dependencies.service.openDirect(peer);
    return null;
  }, failed: l10n.couldNotStartChat);
  if (chat == null || !context.mounted) return;
  pages.pop();
  if (host.mounted) {
    await AppRoutes.current.openChat(host, dependencies, chat!);
  }
}
