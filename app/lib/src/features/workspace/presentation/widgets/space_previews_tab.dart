import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/json_read.dart';
import '../../../../data/services/buddy_service.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/panel_empty.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../computer/presentation/preview_thumbnail.dart';
import '../../../computer/presentation/preview_view.dart';
import '../../../computer/presentation/space_computer.dart';
import '../../../../data/providers.dart';

/// The pages the space's computer serves through the node's gateway, each
/// shown as a small browser window: live while the computer is awake, dark
/// while it sleeps. Opening one wakes the computer and starts its app when
/// needed, then shows it on the desk or in a sheet.
class SpacePreviewsTab extends ConsumerStatefulWidget {
  const SpacePreviewsTab({
    super.key,
    required this.spaceId,
  });
  final String spaceId;
  @override
  ConsumerState<SpacePreviewsTab> createState() => _SpacePreviewsTabState();
}

class _SpacePreviewsTabState extends ConsumerState<SpacePreviewsTab> {
  late final SpaceComputer _computer = SpaceComputer.of(
    ref.read(buddyServiceProvider),
    widget.spaceId,
  );
  List<PublishedPreview> _previews = const [];
  bool _loading = true;
  String _rev = '';

  @override
  void initState() {
    super.initState();
    _computer.addListener(_computerChanged);
    reload();
  }

  @override
  void dispose() {
    _computer.removeListener(_computerChanged);
    super.dispose();
  }

  void _computerChanged() {
    if (!mounted) return;
    // A computer that changed may have new previews (an agent publishing
    // one as it works): read them again.
    if (_computer.info.rev != _rev) {
      _rev = _computer.info.rev;
      unawaited(reload(quiet: true));
    }
    setState(() {});
  }

  Future<void> reload({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    var previews = _previews;
    try {
      final listed = asJsonMap(
        await ref.read(buddyServiceProvider).invokeAction(
          'spaces',
          'proxy_list',
          body: {'space': widget.spaceId},
          timeout: const Duration(minutes: 1),
        ),
      );
      previews = [
        for (final m in asJsonMaps(listed['proxies'] ?? listed['previews']))
          PublishedPreview.fromJson(m),
      ].where((p) => p.kind == 'preview').toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _previews = previews;
      _loading = false;
    });
  }

  void _open(PublishedPreview p) => openPreview(
    context,
    ref.read(buddyServiceProvider),
    spaceId: widget.spaceId,
    page: p.page,
    title: p.title,
  );

  Future<void> _publish() async {
    final published = await showAppDialog<PublishedPreview>(
      context: context,
      builder: (_) => _PublishDialog(
        service: ref.read(buddyServiceProvider),
        spaceId: widget.spaceId,
      ),
    );
    if (published == null || !mounted) return;
    await reload(quiet: true);
    if (mounted) context.showMessage('${published.title} published');
  }

  Future<void> _remove(PublishedPreview p) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(AppIcons.unlink),
        title: Text(context.l10n.remove5(p.title)),
        content: Text(
          context.l10n.itsLinkStopsWorkingTheApp,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.l10n.remove),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).invokeAction(
        'spaces',
        'proxy_delete',
        body: {'proxy': p.id},
      );
      setState(() => _previews = [..._previews]..remove(p));
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.removeFailed(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _computer.state;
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
          child: _loading
              ? const SkeletonList(
                  item: SkeletonCard(mediaHeight: 0),
                  spacing: 10,
                )
              : RefreshIndicator(
                  onRefresh: reload,
                  child: _previews.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(height: context.space(24)),
                            PanelEmpty(
                              compact: true,
                              icon: AppIcons.appWindow,
                              title: context.l10n.noPreviewsYet,
                              message:
                                  context.l10n.whenAnAppRunsOnThe,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: context.insets(const EdgeInsets.only(bottom: 8)),
                          itemCount: _previews.length,
                          separatorBuilder: (_, __) =>
                              SizedBox(height: context.space(10)),
                          itemBuilder: (context, i) => _PreviewCard(
                            service: ref.read(buddyServiceProvider),
                            preview: _previews[i],
                            state: state,
                            onOpen: () => _open(_previews[i]),
                            onRemove: () => _remove(_previews[i]),
                          ),
                        ),
                ),
        ),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.service,
    required this.preview,
    required this.state,
    required this.onOpen,
    required this.onRemove,
  });
  final BuddyService service;
  final PublishedPreview preview;
  final ComputerState state;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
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
              PreviewThumbnail(
                service: service,
                preview: preview,
                state: state,
              ),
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
                          style: TextStyle(
                            fontSize: context.text.label,
                            fontWeight: context.weight(700),
                          ),
                        ),
                        Text(
                          context.l10n.port(preview.port),
                          style: TextStyle(
                            fontSize: context.text.small,
                            color: scheme.onSurfaceVariant,
                          ),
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
                      'copy' => copyPreviewLink(context, service, preview.page),
                      _ => onRemove(),
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'copy',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(AppIcons.link),
                          title: Text(context.l10n.copyLink),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'remove',
                        child: ListTile(
                          dense: true,
                          leading: const Icon(AppIcons.unlink),
                          title: Text(context.l10n.remove),
                        ),
                      ),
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
class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.service, required this.spaceId});
  final BuddyService service;
  final String spaceId;
  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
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
      final r = asJsonMap(
        await widget.service.invokeAction(
          'spaces',
          'proxy_create',
          body: {
            'space': widget.spaceId,
            'port': port,
            if (_name.text.trim().isNotEmpty) 'title': _name.text.trim(),
          },
          // Publishing wakes the computer when it sleeps.
          timeout: const Duration(minutes: 5),
        ),
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        PublishedPreview.fromJson({...r, 'id': r['proxy_id'] ?? r['id']}),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(AppIcons.link),
    title: Text(context.l10n.publishAPort),
    content: SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.givesWhatAnAppServesOn,
            style: TextStyle(fontSize: context.text.label),
          ),
          SizedBox(height: context.space(14)),
          TextField(
            controller: _port,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: context.l10n.port2,
              hintText: '3000',
            ),
            onSubmitted: (_) => _submit(),
          ),
          SizedBox(height: context.space(10)),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.l10n.nameOptional,
              hintText: context.l10n.myApp,
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            SizedBox(height: context.space(10)),
            Text(
              _error!,
              style: TextStyle(
                fontSize: context.text.small,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(context.l10n.publish),
      ),
    ],
  );
}
