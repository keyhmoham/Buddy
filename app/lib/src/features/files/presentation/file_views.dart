import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/format_bytes.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/rich_text/rich_post_content.dart';

/// Markdown laid out as the app's messages and posts are.
class MarkdownPage extends StatelessWidget {
  const MarkdownPage(this.source, {super.key});
  final String source;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: context.insets(const EdgeInsets.fromLTRB(22, 18, 22, 32)),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        // Read as a page: a little larger than a message.
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.15,
          maxScaleFactor: 1.6,
          child: SelectionArea(child: RichPostContent(source)),
        ),
      ),
    ),
  );
}

/// A picture on a checkerboard, zoomed and panned with the fingers, the
/// wheel or the buttons.
class Zoomable extends StatefulWidget {
  const Zoomable({super.key, required this.child});
  final Widget child;
  @override
  State<Zoomable> createState() => _ZoomableState();
}

class _ZoomableState extends State<Zoomable> {
  final _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _zoom(double by) {
    final scale = (_transform.value.getMaxScaleOnAxis() * by).clamp(.5, 12.0);
    setState(() => _transform.value = Matrix4.diagonal3Values(scale, scale, 1));
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _Checkerboard(
              Theme.of(context).colorScheme.surfaceContainerLow,
              Theme.of(context).colorScheme.surfaceContainerHigh,
            ),
          ),
        ),
        Positioned.fill(
          child: InteractiveViewer(
            transformationController: _transform,
            minScale: .5,
            maxScale: 12,
            boundaryMargin: context.insets(const EdgeInsets.all(200)),
            child: Center(
              child: Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: widget.child,
              ),
            ),
          ),
        ),
        PositionedDirectional(
          end: 10,
          bottom: 10,
          child: Material(
            color: context.surfaceColor(SurfaceRole.overlay),
            shape: context.style.shapeOf(context.corners(16)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.l10n.zoomOut,
                  onPressed: () => _zoom(1 / 1.4),
                  icon: Icon(AppIcons.zoomOut, size: context.iconSize(19)),
                ),
                IconButton(
                  tooltip: context.l10n.fit,
                  onPressed: () =>
                      setState(() => _transform.value = Matrix4.identity()),
                  icon: Icon(AppIcons.expand, size: context.iconSize(19)),
                ),
                IconButton(
                  tooltip: context.l10n.zoomIn,
                  onPressed: () => _zoom(1.4),
                  icon: Icon(AppIcons.zoomIn, size: context.iconSize(19)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Checkerboard extends CustomPainter {
  _Checkerboard(this.a, this.b);
  final Color a, b;
  @override
  void paint(Canvas canvas, Size size) {
    const cell = 12.0;
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final paint = Paint()..color = b;
    for (var y = 0.0; y < size.height; y += cell) {
      for (
        var x = ((y / cell).floor().isEven ? 0.0 : cell);
        x < size.width;
        x += cell * 2
      ) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Checkerboard old) => old.a != a || old.b != b;
}

/// A PDF as pages of a book, with the page number and zoom.
class PdfView extends StatefulWidget {
  const PdfView({super.key, required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
  @override
  State<PdfView> createState() => _PdfViewState();
}

class _PdfViewState extends State<PdfView> {
  final _controller = PdfViewerController();
  int _page = 1, _pages = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: PdfViewer.data(
            widget.bytes,
            sourceName: widget.name,
            controller: _controller,
            params: PdfViewerParams(
              margin: 12,
              backgroundColor: context.surfaceColor(SurfaceRole.page),
              onViewerReady: (doc, controller) =>
                  setState(() => _pages = doc.pages.length),
              onPageChanged: (page) {
                if (page != null) setState(() => _page = page);
              },
              errorBannerBuilder: (context, error, stack, ref) => FileMessage(
                icon: AppIcons.fileText,
                title: context.l10n.thisPdfCouldNotBeOpened,
                detail: '$error',
              ),
            ),
          ),
        ),
        if (_pages > 0)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                color: context.surfaceColor(SurfaceRole.overlay),
                shape: context.style.shapeOf(context.corners(20)),
                elevation: 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: context.l10n.previousPage,
                      onPressed: _page <= 1
                          ? null
                          : () => _controller.goToPage(pageNumber: _page - 1),
                      icon: const Icon(AppIcons.chevronBack),
                    ),
                    Text(
                      '$_page / $_pages',
                      style: TextStyle(
                        fontWeight: context.weight(700),
                        fontFeatures: [const FontFeature.tabularFigures()],
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.nextPage,
                      onPressed: _page >= _pages
                          ? null
                          : () => _controller.goToPage(pageNumber: _page + 1),
                      icon: const Icon(AppIcons.chevronForward),
                    ),
                    SizedBox(width: context.space(4)),
                    IconButton(
                      tooltip: context.l10n.zoomOut,
                      onPressed: () => _controller.zoomDown(),
                      icon: Icon(AppIcons.zoomOut, size: context.iconSize(19)),
                    ),
                    IconButton(
                      tooltip: context.l10n.zoomIn,
                      onPressed: () => _controller.zoomUp(),
                      icon: Icon(AppIcons.zoomIn, size: context.iconSize(19)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A font file: its name and a sample set in it.
class FontPreview extends StatefulWidget {
  const FontPreview({super.key, required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
  @override
  State<FontPreview> createState() => _FontPreviewState();
}

class _FontPreviewState extends State<FontPreview> {
  String? _family;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadFont();
  }

  Future<void> _loadFont() async {
    final family =
        'workspace-font-${widget.name.hashCode}-${widget.bytes.length}';
    try {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(widget.bytes)))).load();
      if (mounted) setState(() => _family = family);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return HexView(widget.bytes);
    final family = _family;
    if (family == null) {
      return Padding(
        padding: context.insets(const EdgeInsets.all(24)),
        child: const SkeletonParagraph(lines: 4, lineHeight: 24),
      );
    }
    return ListView(
      padding: context.insets(const EdgeInsets.all(24)),
      children: [
        Text(widget.name, style: TextStyle(fontFamily: family, fontSize: 34)),
        SizedBox(height: context.space(18)),
        for (final size in const [12.0, 18.0, 24.0, 36.0, 54.0])
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 14)),
            child: Text(
              context.l10n.theQuickBrownFoxJumpsOver,
              style: TextStyle(fontFamily: family, fontSize: size),
            ),
          ),
        Text(
          context.l10n.abcdefghijklmnopqrstuvwxyzAbcdefghijklmnopqr,
          style: TextStyle(fontFamily: family, fontSize: context.text.heading, height: 1.5),
        ),
      ],
    );
  }
}

/// Bytes as a hex dump (the first part of a large file).
class HexView extends StatelessWidget {
  const HexView(this.bytes, {super.key});
  final Uint8List bytes;
  static const _limit = 64 * 1024;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = bytes.length > _limit ? bytes.sublist(0, _limit) : bytes;
    final rows = (shown.length / 16).ceil();
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: context.surfaceColor(SurfaceRole.inset),
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
          child: Text(
            bytes.length > _limit
                ? context.l10n.binaryFileSizeTruncated(formatBytes(bytes.length), formatBytes(_limit))
                : context.l10n.binaryFileSize(formatBytes(bytes.length)),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: context.insets(const EdgeInsets.all(12)),
            itemCount: rows,
            itemBuilder: (_, r) {
              final line = shown.sublist(
                r * 16,
                (r * 16 + 16).clamp(0, shown.length),
              );
              final hex = [
                for (final b in line) b.toRadixString(16).padLeft(2, '0'),
              ].join(' ');
              final ascii = String.fromCharCodes([
                for (final b in line) b >= 32 && b < 127 ? b : 46,
              ]);
              return Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${(r * 16).toRadixString(16).padLeft(8, '0')}  ',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    TextSpan(text: hex.padRight(49)),
                    TextSpan(
                      text: ' $ascii',
                      style: TextStyle(color: scheme.primary),
                    ),
                  ],
                ),
                softWrap: false,
                style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small),
              );
            },
          ),
        ),
      ],
    );
  }
}

class FileMessage extends StatelessWidget {
  const FileMessage({super.key, 
    required this.icon,
    required this.title,
    this.detail = '',
    this.onRetry,
  });
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: context.iconSize(40), color: scheme.outline),
            SizedBox(height: context.space(10)),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: context.weight(700)),
            ),
            if (detail.isNotEmpty) ...[
              SizedBox(height: context.space(4)),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              SizedBox(height: context.space(12)),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: Icon(AppIcons.refreshCw, size: context.iconSize(18)),
                label: Text(context.l10n.tryAgain),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
