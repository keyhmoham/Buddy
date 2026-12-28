import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/l10n/when.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/providers.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/app_tag.dart';
import '../../../../design/widgets/glass_surface.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../data/room_reads.dart';

/// Opens a sheet of the current body and every earlier wording of [message].
Future<void> showMessageEditHistory(BuildContext context, {required RoomMessage message}) => showAdaptivePanel<void>(
  context,
  _MessageEditHistorySheet(message: message),
  breakpoint: 720,
  maxWidth: 520,
  maxHeight: 720,
  heightFactor: .72,
);

class _MessageEditHistorySheet extends ConsumerStatefulWidget {
  const _MessageEditHistorySheet({required this.message});
  final RoomMessage message;

  @override
  ConsumerState<_MessageEditHistorySheet> createState() => _MessageEditHistorySheetState();
}

class _MessageEditHistorySheetState extends ConsumerState<_MessageEditHistorySheet> {
  @override
  Widget build(BuildContext context) => PanelScaffold(
    header: PanelHeader(
      title: context.l10n.editHistory,
      subtitle: context.l10n.earlierWordingOfThisMessageNewest,
      onClose: () => Navigator.maybePop(context),
    ),
    body: _body(),
  );

  Widget _body() {
    final read = ref.watch(messageEditsProvider(widget.message.id));
    if (read.isLoading) return const SettingsLoading();
    if (!read.hasValue) {
      return SingleChildScrollView(
        child: SettingsError(
          errorText(read.error!),
          onRetry: () => ref.invalidate(messageEditsProvider(widget.message.id)),
        ),
      );
    }
    final history = read.requireValue;
    final now = history.current, unread = now.at.millisecondsSinceEpoch == 0;
    return ListView(
      children: [
        _version(
          context.l10n.current,
          now.body.isEmpty ? widget.message.body : now.body,
          unread ? widget.message.editedAt ?? widget.message.createdAt : now.at,
          current: true,
        ),
        for (final (i, before) in history.previous.indexed) ...[
          SizedBox(height: context.space(8)),
          _version(
            i == history.previous.length - 1 ? context.l10n.original : context.l10n.earlier,
            before.body,
            before.at,
          ),
        ],
        if (history.previous.isEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 16)),
            child: Text(
              context.l10n.noEarlierWordingIsKeptFor,
              textAlign: TextAlign.center,
              style: AppRow.subtitleStyle(context),
            ),
          ),
      ],
    );
  }

  Widget _version(String label, String body, DateTime at, {bool current = false}) {
    final p = context.palette, service = ref.read(buddyServiceProvider);
    return GlassSurface(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppTag(label, color: current ? null : p.muted),
                const Spacer(),
                Text(whenOf(context, at), style: AppRow.subtitleStyle(context)),
              ],
            ),
            SizedBox(height: context.space(10)),
            if (body.trim().isEmpty)
              Text(context.l10n.emptyMessage, style: AppRow.subtitleStyle(context))
            else
              DefaultTextStyle.merge(
                style: TextStyle(fontSize: context.text.body, height: 1.4, color: p.ink),
                child: RichPostContent(body, headers: service.authHeaders(), resolveUrl: service.resolveContentUrl),
              ),
          ],
        ),
      ),
    );
  }
}
