import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../../shared/links/external_link.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../data/app_catalog.dart';

/// What a server of the directory is and does; true when the person adds it.
Future<bool> showDirectoryServer(BuildContext context, GlamaConnector server, {required bool added}) async =>
    await showAppForm<bool>(context, _ServerSheet(server: server, added: added), maxWidth: 520) == true;

/// The picture of a server of the directory.
class DirectoryPicture extends StatelessWidget {
  const DirectoryPicture(this.server, {super.key});
  final GlamaConnector server;

  @override
  Widget build(BuildContext context) =>
      AppAvatar(server.name, size: 44, image: server.thumbnail.isEmpty ? null : NetworkImage(server.thumbnail));
}

class _ServerSheet extends ConsumerWidget {
  const _ServerSheet({required this.server, required this.added});
  final GlamaConnector server;
  final bool added;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // The row said what it could; the rest arrives while it is read.
    final read = ref.watch(directoryServerProvider(server.key));
    final c = read.value ?? server;
    final tools = toolPreview(c.tools);
    return AppFormFrame(
      title: c.name,
      subtitle: c.description,
      cancels: !added,
      submit: added ? l10n.done : l10n.add2,
      onSubmit: () => Navigator.pop(context, !added),
      children: [
        ListCard(
          children: [
            if (authSentence(c.auth).isNotEmpty) QuietTile(icon: AppIcons.logIn, label: authSentence(c.auth)),
            if (c.healthy == false)
              QuietTile(icon: AppIcons.circleAlert, label: l10n.notAnsweringLately, warning: true),
            if (c.qualityLabel.isNotEmpty)
              QuietTile(
                icon: AppIcons.star,
                label: l10n.quality,
                trailing: Text(c.qualityLabel, style: AppRow.subtitleStyle(context)),
              ),
          ],
        ),
        if (tools.shown.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppFieldLabel(l10n.whatItCanDo),
              ListCard(
                children: [
                  for (final t in tools.shown)
                    AppRow(
                      title: t.label,
                      titleLines: 2,
                      subtitle: t.description.isEmpty
                          ? null
                          : Text(
                              t.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppRow.subtitleStyle(context),
                            ),
                    ),
                  if (tools.more > 0) AppRow(title: l10n.andMore(tools.more), titleColor: context.palette.secondary),
                ],
              ),
            ],
          )
        else if (read.isLoading)
          const SkeletonList(itemCount: 3, padding: EdgeInsets.zero),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: context.space(16),
          children: [
            ExternalLink(url: c.glamaUrl, label: l10n.viewOnGlama),
            if (c.repository.isNotEmpty) ExternalLink(url: c.repository, label: l10n.source),
            if (c.docs.isNotEmpty) ExternalLink(url: c.docs, label: l10n.docs),
          ],
        ),
      ],
    );
  }
}
