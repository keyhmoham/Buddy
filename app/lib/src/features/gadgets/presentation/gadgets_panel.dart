import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../computer/presentation/preview_view.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart' deferred as elpian_app;
import '../data/gadgets_api.dart';
import 'gadgets.dart';

/// The App UI view library, loaded on first use (once).
final _elpianApp = DeferredLoader(() => elpian_app.loadLibrary());

/// Loads the App UI view library gadgets show.
Future<void> loadGadgetViews() async => _elpianApp.ensure();

/// A gadget's screen: the same App UI host as a desk app (Elpian natively, or
/// web in the sandboxed frame), without window chrome.
class GadgetView extends StatelessWidget {
  const GadgetView({super.key, required this.gadget, this.spaceId = '', this.roomId = ''});
  final GadgetInfo gadget;
  final String spaceId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final space = gadget.appWide ? spaceId : gadget.spaceId;
    if (!gadget.isApp) {
      return Center(child: Text(context.l10n.thisGadgetHasNoAppUi, style: Theme.of(context).textTheme.bodyMedium));
    }
    final page = gadget.preview;
    final title = gadget.name;
    // Frameless gadget host: no desk window chrome / web strip — the
    // gadget draws its own shape. Desk apps keep CardWindow frames.
    if (gadget.web || gadget.entry.isEmpty) {
      return LivePreview(
        key: ValueKey('gadget-web-${gadget.id}-$page'),
        spaceId: space,
        title: title,
        page: page,
        embed: 'gadget',
        frameless: true,
      );
    }
    return LivePreview(
      key: ValueKey('gadget-elpian-${gadget.id}-$page-${gadget.entry}'),
      spaceId: space,
      title: title,
      page: page,
      embed: 'gadget',
      frameless: true,
      content: (_) => _DeferredElpianAppView(
        key: ValueKey('gadget-elpian-view-${gadget.id}'),
        page: page,
        entry: gadget.entry,
        spaceId: space,
        roomId: roomId,
        title: title,
      ),
    );
  }
}

/// Loads the Elpian app host library the first time a native gadget opens.
class _DeferredElpianAppView extends ConsumerStatefulWidget {
  const _DeferredElpianAppView({
    super.key,
    required this.page,
    required this.entry,
    required this.spaceId,
    required this.roomId,
    required this.title,
  });
  final String page;
  final String entry;
  final String spaceId;
  final String roomId;
  final String title;

  @override
  ConsumerState<_DeferredElpianAppView> createState() => _DeferredElpianAppViewState();
}

class _DeferredElpianAppViewState extends ConsumerState<_DeferredElpianAppView> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _ready = _elpianApp.isLoaded;
    if (!_ready) {
      _elpianApp.ensure()?.then((_) {
        if (mounted) setState(() => _ready = true);
      }).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    }
    return elpian_app.ElpianAppView(
      page: widget.page,
      entry: widget.entry,
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      title: widget.title,
    );
  }
}

/// Opens [gadget] as a page of its own, whatever its placement.
Future<void> openGadgetPage(BuildContext context, GadgetInfo gadget, {String spaceId = '', String roomId = ''}) =>
    AppRoutes.current.open(
      context,
      AppPaths.gadget(gadget.id, space: spaceId, room: roomId),
      known: gadget,
    );

/// The gadget [id] as a page. It is the person's own, or one of the space
/// [spaceId]; [known] where it was just on the screen.
class GadgetPage extends ConsumerStatefulWidget {
  const GadgetPage({super.key, required this.id, this.known, this.spaceId = '', this.roomId = ''});
  final String id, spaceId, roomId;
  final Object? known;

  @override
  ConsumerState<GadgetPage> createState() => _GadgetPageState();
}

class _GadgetPageState extends ConsumerState<GadgetPage> {
  GadgetsLease? _lease;

  @override
  void initState() {
    super.initState();
    if (widget.known is GadgetInfo || widget.spaceId.isEmpty) return;
    // Not while building: others show the gadgets too.
    Future.microtask(() {
      if (mounted) _lease = ref.read(gadgetsProvider.notifier).lease(widget.spaceId);
    });
  }

  @override
  void dispose() {
    final lease = _lease;
    if (lease != null) Future.microtask(lease.release);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gadgets = ref.watch(gadgetsProvider);
    final gadget = widget.known is GadgetInfo
        ? widget.known! as GadgetInfo
        : gadgets.manageable.where((g) => g.id == widget.id).firstOrNull;
    return Scaffold(
      appBar: PageAppBar(title: Text(gadget?.name ?? '')),
      body: SafeArea(
        child: gadget != null
            ? GadgetView(gadget: gadget, spaceId: widget.spaceId, roomId: widget.roomId)
            : gadgets.loading
            ? const SkeletonPage()
            : PanelEmpty(
                icon: AppIcons.puzzle,
                title: inlineText(context, 'This gadget is not here', 'این ابزارک پیدا نشد'),
                message: inlineText(context, 'It may have been removed.', 'شاید برداشته شده باشد.'),
              ),
      ),
    );
  }
}
