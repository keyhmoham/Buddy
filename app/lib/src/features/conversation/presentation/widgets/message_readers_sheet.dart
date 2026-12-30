import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/l10n/when.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/receipt.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../data/room_reads.dart';

/// Opens a sheet of who has seen a message, as [ask] tells it.
Future<void> showMessageReaders(
  BuildContext context, {
  required Future<MessageReaders> Function() ask,
  required ImageProvider<Object>? Function(MessageReader reader) pictureOf,
}) => showAdaptivePanel<void>(
  context,
  _MessageReadersSheet(ask: ask, pictureOf: pictureOf),
  breakpoint: 720,
  maxWidth: 420,
  maxHeight: 560,
  heightFactor: .56,
);

class _MessageReadersSheet extends ConsumerWidget {
  const _MessageReadersSheet({required this.ask, required this.pictureOf});
  final Future<MessageReaders> Function() ask;
  final ImageProvider<Object>? Function(MessageReader reader) pictureOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = messageReadersProvider(ask), read = ref.watch(asked);
    return PanelScaffold(
      header: PanelHeader(title: context.l10n.seenBy, onClose: () => Navigator.maybePop(context)),
      body: read.isLoading
          ? const SettingsLoading()
          : !read.hasValue
          ? SingleChildScrollView(child: SettingsError(errorText(read.error!), onRetry: () => ref.invalidate(asked)))
          : _list(context, read.requireValue),
    );
  }

  Widget _list(BuildContext context, MessageReaders read) {
    final MessageReaders(:readers, :complete) = read;
    return ListView(
      children: [
        if (readers.isNotEmpty) ListCard(children: [for (final who in readers) _row(context, who)]),
        if (readers.isEmpty || !complete)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 16, 16, 8)),
            child: Text(
              [
                if (readers.isEmpty) context.l10n.seenByNobodyYet,
                if (!complete) context.l10n.seenBySomeUnknown,
              ].join('\n'),
              textAlign: TextAlign.center,
              style: AppRow.subtitleStyle(context),
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, MessageReader who) {
    final picture = pictureOf(who);
    return AppRow(
      leading: AppAvatar(who.name, image: picture, avatar: picture == null ? who.avatar : null),
      title: who.name,
      time: whenOf(context, who.at),
    );
  }
}
