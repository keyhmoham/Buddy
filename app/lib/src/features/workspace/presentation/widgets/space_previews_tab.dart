import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../design/widgets/panel_empty.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/computer.dart';
import '../../../computer/presentation/preview_thumbnail.dart';
import '../../../computer/presentation/preview_view.dart';
import '../../../computer/presentation/space_computer.dart';

/// The pages the space's computer serves through the node's gateway, each
/// shown as a small browser window: live while the computer is awake, dark
/// while it sleeps. Opening one wakes the computer and starts its app when
/// needed, then shows it on the desk or in a sheet.
class SpacePreviewsTab extends ConsumerStatefulWidget {
  const SpacePreviewsTab({super.key, required this.spaceId});
  final String spaceId;
  @override
  ConsumerState<SpacePreviewsTab> createState() => _SpacePreviewsTabState();
}

class _SpacePreviewsTabState extends ConsumerState<SpacePreviewsTab> {
  late final _previews = previewsProvider(widget.spaceId);

  void _open(PublishedPreview p) => openPreview(context, spaceId: widget.spaceId, page: p.page, title: p.title);

  Future<void> _publish() async {
    final published = await showAppForm<PublishedPreview>(
      context,
      _PublishForm(spaceId: widget.spaceId),
      maxWidth: 460,
    );
    if (published != null && mounted) context.showMessage(context.l10n.isPublished(published.title));
  }

  Future<void> _remove(PublishedPreview p) async {
    final ok = await askFirst(
      context,
      title: context.l10n.remove5(p.title),
      text: context.l10n.itsLinkStopsWorkingTheApp,
      action: context.l10n.remove,
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(_previews.notifier).remove(p);
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.removeFailed(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(spaceComputerProvider(widget.spaceId)).state;
    final listed = ref.watch(_previews);
    final previews = listed.value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.tonalIcon(
          onPressed: _publish,
          icon: Icon(AppIcons.link, size: context.iconSize(17)),
          label: Text(context.l10n.publishAPort),
        ),
        SizedBox(height: context.space(10)),
        Expanded(
          child: listed.isLoading && !listed.hasValue
              ? const SkeletonList(item: SkeletonCard(mediaHeight: 0), spacing: 10)
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(_previews.future),
                  child: previews.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(height: context.space(24)),
                            PanelEmpty(
                              compact: true,
                              icon: AppIcons.appWindow,
                              title: context.l10n.noPreviewsYet,
                              message: context.l10n.whenAnAppRunsOnThe,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: context.insets(const EdgeInsets.only(bottom: 8)),
                          itemCount: previews.length,
                          separatorBuilder: (_, _) => SizedBox(height: context.space(10)),
                          itemBuilder: (context, i) => _PreviewCard(
                            preview: previews[i],
                            state: state,
                            onOpen: () => _open(previews[i]),
                            onRemove: () => _remove(previews[i]),
                          ),
                        ),
                ),
        ),
      ],
    );
  }
}

class _PreviewCard extends ConsumerWidget {
  const _PreviewCard({required this.preview, required this.state, required this.onOpen, required this.onRemove});
  final PublishedPreview preview;
  final ComputerState state;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final corners = ThemeChrome.cardCorners(context);
    return Material(
      color: ThemeChrome.cardFillColor(context),
      shape: context.style.shapeOf(corners),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: context.style.shapeOf(corners),
        onTap: onOpen,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PreviewThumbnail(preview: preview, state: state),
              SizedBox(height: context.space(8)),
              Row(
                children: [
                  SizedBox(width: context.space(4)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          preview.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                        ),
                        Text(
                          context.l10n.port(preview.port),
                          style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: onOpen,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: context.insets(const EdgeInsets.symmetric(horizontal: 14)),
                    ),
                    child: Text(context.l10n.open),
                  ),
                  AppPopupMenuButton<String>(
                    tooltip: context.l10n.more,
                    iconSize: context.iconSize(19),
                    padding: EdgeInsets.zero,
                    onSelected: (v) => switch (v) {
                      'copy' => copyPreviewLink(context, preview.page),
                      _ => onRemove(),
                    },
                    itemBuilder: (_) => [
                      menuItem('copy', AppIcons.link, context.l10n.copyLink),
                      menuItem('remove', AppIcons.unlink, context.l10n.remove),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Publishes a port of the computer: what is served there gets a link.
class _PublishForm extends ConsumerStatefulWidget {
  const _PublishForm({required this.spaceId});
  final String spaceId;
  @override
  ConsumerState<_PublishForm> createState() => _PublishFormState();
}

class _PublishFormState extends ConsumerState<_PublishForm> {
  final _port = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _port.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final port = int.tryParse(_port.text.trim());
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = appL10n.data('A port is a number from 1 to 65535.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final published = await ref
          .read(previewsProvider(widget.spaceId).notifier)
          .publish(port, title: _name.text.trim());
      if (mounted) Navigator.pop(context, published);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.publishAPort,
    subtitle: context.l10n.givesWhatAnAppServesOn,
    submit: context.l10n.publish,
    busy: _busy,
    error: _error ?? '',
    onSubmit: _submit,
    children: [
      AppTextField(
        controller: _port,
        label: context.l10n.port2,
        hint: '3000',
        autofocus: true,
        keyboard: TextInputType.number,
        formatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
      ),
      AppTextField(
        controller: _name,
        label: context.l10n.nameOptional,
        hint: context.l10n.myApp,
        onSubmitted: (_) => _submit(),
      ),
    ],
  );
}
