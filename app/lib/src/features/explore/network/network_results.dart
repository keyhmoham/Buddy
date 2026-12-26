import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shape.dart';
import '../../../data/models/messenger_find.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../../shared/widgets/profile_menu.dart' show openMessengerSettings;
import '../../../shared/widgets/segmented_tab_bar.dart';
import '../../bridges/chat/media_view.dart' show durationLabel, humanSize;
import '../../bridges/network_mark.dart';
import '../../bridges/platform_traits.dart';
import '../../bridges/profile/profile_page.dart' show ProfileAvatar;
import '../explore_text.dart';
import 'found_actions.dart';
import 'found_sheets.dart';
import 'network_search.dart';

String findKindLabel(BuildContext context, String kind, {bool popular = false}) => switch (kind) {
      FindKinds.people => exploreText(context, 'People', 'افراد'),
      FindKinds.channels => popular ? exploreText(context, 'Channels for you', 'کانال‌های پیشنهادی') : exploreText(context, 'Channels', 'کانال‌ها'),
      FindKinds.groups => exploreText(context, 'Groups', 'گروه‌ها'),
      FindKinds.servers => popular ? exploreText(context, 'Popular servers', 'سرورهای محبوب') : exploreText(context, 'Servers', 'سرورها'),
      FindKinds.joined => exploreText(context, 'Your servers', 'سرورهای شما'),
      FindKinds.bots => exploreText(context, 'Bots', 'ربات‌ها'),
      FindKinds.apps => popular ? exploreText(context, 'Popular mini apps', 'مینی‌اپ‌های محبوب') : exploreText(context, 'Mini apps', 'مینی‌اپ‌ها'),
      FindKinds.feeds => popular ? exploreText(context, 'Popular feeds', 'فیدهای محبوب') : exploreText(context, 'Feeds', 'فیدها'),
      FindKinds.packs => exploreText(context, 'Starter packs', 'بسته‌های آغازین'),
      FindKinds.posts => exploreText(context, 'Public posts', 'پست‌های عمومی'),
      FindKinds.messages => exploreText(context, 'Messages in your networks', 'پیام‌ها در شبکه‌های شما'),
      FindKinds.media => exploreText(context, 'Media', 'رسانه'),
      _ => kind,
    };

String _mediaLabel(BuildContext context, String m) => switch (m) {
      'photo' => exploreText(context, 'Photos', 'عکس'),
      'video' => exploreText(context, 'Videos', 'ویدیو'),
      'gif' => exploreText(context, 'GIFs', 'گیف'),
      'file' => exploreText(context, 'Files', 'فایل'),
      'link' => exploreText(context, 'Links', 'پیوند'),
      'music' => exploreText(context, 'Music', 'موسیقی'),
      'voice' => exploreText(context, 'Voice', 'صدا'),
      _ => m,
    };

/// The networks a search goes to, in one row that is both the choice and the progress: a tap on a badge turns the
/// network on or off, the ring around it turns while the network answers, and a dot says it could not.
class NetworkBar extends StatelessWidget {
  const NetworkBar({super.key, required this.search, required this.dependencies});
  final NetworkSearch search;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    final sources = search.sourcesOf(search.kinds);
    if (sources.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final on = [for (final s in sources) if (search.isOn(s)) s];
    final waiting = search.submitted == null;
    final q = search.hasQuery;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GlassSurface(
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sources.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, i) => _SourceBadge(source: sources[i], search: search),
                  ),
                ),
              ),
              IconButton(
                tooltip: exploreText(context, 'Where to search', 'کجا جستجو شود'),
                visualDensity: VisualDensity.compact,
                onPressed: () => unawaited(showAppSheet<void>(context, SourcesSheet(search: search, dependencies: dependencies))),
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
              if (waiting && q)
                FilledButton(
                  key: const ValueKey('explore-search-networks'),
                  onPressed: on.isEmpty ? null : search.submit,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 16), shape: const StadiumBorder(), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: Text(exploreText(context, 'Search', 'جستجو')),
                ),
            ]),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6, end: 4),
              child: Text(_line(context, on, waiting, q), style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
            ),
          ]),
        ),
      ),
    );
  }

  String _line(BuildContext context, List<FindSource> on, bool waiting, bool q) {
    if (on.isEmpty) return exploreText(context, 'Tap a network to search it too.', 'برای جستجو در یک شبکه روی آن بزنید.');
    final names = [for (final s in on.take(2)) s.login.isNotEmpty && s.name.isNotEmpty ? s.name : networkName(s.platform)];
    final more = on.length - names.length;
    final list = more > 0 ? exploreText(context, '${names.join(', ')} and $more more', '${names.map(isolated).join('، ')} و ${countOf(context, more)} شبکه‌ی دیگر') : names.join(exploreText(context, ' and ', ' و '));
    final idle = on.every((s) => search.stateOf(s) == FindState.idle);
    if (waiting || idle) return q ? exploreText(context, 'Also search $list', 'جستجو در $list هم') : list;
    final left = [for (final s in on) if (search.stateOf(s) == FindState.loading) s];
    if (left.isNotEmpty) return exploreText(context, 'Waiting for ${networkName(left.first.platform)}${left.length > 1 ? ' and ${left.length - 1} more' : ''}…', 'در انتظار ${networkName(left.first.platform)}${left.length > 1 ? ' و ${countOf(context, left.length - 1)} شبکه‌ی دیگر' : ''}…');
    return exploreText(context, 'Searched $list', 'جستجو شد: $list');
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source, required this.search});
  final FindSource source;
  final NetworkSearch search;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = search.isOn(source);
    final state = on ? search.stateOf(source) : FindState.idle;
    final name = networkName(source.platform);
    return Tooltip(
      message: source.name == name ? name : '$name · ${source.name}',
      child: Semantics(
        button: true,
        toggled: on,
        label: name,
        child: InkResponse(
          key: ValueKey('find-source-${source.key}'),
          radius: 24,
          onTap: () => unawaited(toggleSource(context, search, source, !on)),
          child: SizedBox.square(
            dimension: 42,
            child: Stack(alignment: Alignment.center, children: [
              if (state == FindState.loading)
                const SizedBox.square(dimension: 40, child: CircularProgressIndicator(strokeWidth: 2.2))
              else
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 2, color: on ? scheme.primary : scheme.outlineVariant)),
                ),
              Opacity(opacity: on ? 1 : .4, child: PlatformBadge(platform: source.platform, size: 32)),
              if (state == FindState.failed) PositionedDirectional(end: 1, bottom: 1, child: _dot(context, Icons.priority_high_rounded, scheme.error, scheme.onError)),
              if (state == FindState.done) PositionedDirectional(end: 1, bottom: 1, child: _dot(context, Icons.check_rounded, scheme.primary, scheme.onPrimary)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _dot(BuildContext context, IconData i, Color bg, Color fg) => Container(
        width: 15,
        height: 15,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.surface, width: 1.5)),
        child: Icon(i, size: 9, color: fg),
      );
}

/// Turns a network on or off. One whose only searches may cost the account asks first.
Future<void> toggleSource(BuildContext context, NetworkSearch search, FindSource s, bool on) async {
  if (on && s.onlyRisky && !search.isCareful(s)) {
    if (await _agreeToRisk(context, s)) search.setCareful(s, true);
    return;
  }
  search.setOn(s, on);
}

Future<bool> _agreeToRisk(BuildContext context, FindSource s) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) {
        final net = networkName(s.platform);
        return AlertDialog(
          icon: const Icon(Icons.shield_outlined),
          title: Text(exploreText(c, 'Search $net from here?', 'از اینجا در $net جستجو شود؟')),
          content: Text(exploreText(c, '$net does not allow other apps to search with your account, and may limit or suspend it. Turn this on only if you accept that.', '$net اجازه نمی‌دهد برنامه‌های دیگر با حساب شما جستجو کنند و ممکن است حساب را محدود یا مسدود کند. فقط اگر این را می‌پذیرید روشن کنید.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(exploreText(c, 'Leave it off', 'خاموش بماند'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(exploreText(c, 'Turn on', 'روشن شود'))),
          ],
        );
      },
    ) ??
    false;

/// Which networks are searched and for what, with the risky searches apart.
class SourcesSheet extends StatelessWidget {
  const SourcesSheet({super.key, required this.search, required this.dependencies});
  final NetworkSearch search;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: search,
        builder: (context, _) {
          final scheme = Theme.of(context).colorScheme;
          String kinds(FindSource s, bool risky) => [for (final o in s.offers) if (o.risky == risky) findKindLabel(context, o.kind)].join(exploreText(context, ', ', '، '));
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(exploreText(context, 'Where to search', 'کجا جستجو شود'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(exploreText(context, 'Your words go to a network only when you press Search.', 'نوشته‌ی شما فقط وقتی جستجو را بزنید به شبکه‌ها می‌رود.'), style: TextStyle(color: scheme.onSurfaceVariant)),
                ]),
              ),
              for (final s in search.sources) ...[
                if (!s.onlyRisky)
                  SwitchListTile(
                    secondary: PlatformBadge(platform: s.platform),
                    title: Text(s.name == networkName(s.platform) ? s.name : '${networkName(s.platform)} · ${s.name}'),
                    subtitle: Text(kinds(s, false)),
                    value: search.isOn(s),
                    onChanged: (v) => search.setOn(s, v),
                  ),
                if (s.offers.any((o) => o.risky))
                  SwitchListTile(
                    secondary: s.onlyRisky ? PlatformBadge(platform: s.platform) : const SizedBox(width: 36, child: Icon(Icons.shield_outlined)),
                    title: Text(s.onlyRisky ? networkName(s.platform) : kinds(s, true)),
                    subtitle: Text('${s.onlyRisky ? '${kinds(s, true)}. ' : ''}${exploreText(context, 'May get your account limited', 'ممکن است حساب شما را محدود کند')}'),
                    value: search.isCareful(s) && search.isOn(s),
                    onChanged: (v) async {
                      if (!v || await _agreeToRisk(context, s)) {
                        search.setCareful(s, v);
                        if (!v && s.onlyRisky) search.setOn(s, false);
                      }
                    },
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: OutlinedButton.icon(
                  onPressed: () {
                    final root = Navigator.of(context, rootNavigator: true).context;
                    Navigator.of(context).pop();
                    unawaited(openMessengerSettings(root, dependencies));
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(exploreText(context, 'Connect a messenger', 'اتصال پیام‌رسان')),
                ),
              ),
            ]),
          );
        },
      );
}

/// What the networks answered, one card for each kind of thing, filled as the answers come.
class NetworkSections extends StatefulWidget {
  const NetworkSections({super.key, required this.search, required this.dependencies, required this.kinds, this.brief = false, this.onShowKind});
  final NetworkSearch search;
  final AppDependencies dependencies;

  /// The kinds to show, each a card, in this order.
  final List<String> kinds;

  /// Three answers of each kind, with a way to its own tab ([onShowKind]).
  final bool brief;
  final ValueChanged<String>? onShowKind;

  @override
  State<NetworkSections> createState() => _NetworkSectionsState();
}

class _NetworkSectionsState extends State<NetworkSections> {
  static const _brief = 3, _page = 8;
  final Map<String, int> _shown = {};
  String? _opening;
  String _for = '';

  NetworkSearch get search => widget.search;
  late final FoundActions _actions = FoundActions(widget.dependencies, search);

  String _idOf(FoundAt f) => '${f.source.key}:${f.hit.kind}:${f.hit.id}:${f.hit.message?.id ?? ''}';

  Future<void> _open(Object key, Future<void> Function() act) async {
    if (_opening != null) return;
    setState(() => _opening = '$key');
    try {
      await act();
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = search.submitted ?? '';
    if (q != _for) {
      _for = q;
      _shown.clear();
    }
    final slots = search.slotsOf({...widget.kinds});
    final popular = search.submitted == '';
    final out = <Widget>[];
    var any = false;
    for (final kind in widget.kinds) {
      final mine = [for (final s in slots) if (s.offer.kind == kind) s];
      final hits = search.hitsOf({kind});
      if (hits.isNotEmpty) any = true;
      final offers = [for (final s in mine) if (s.offer.quota && !s.asked && s.quota != null && s.state == FindState.done) s];
      final recent = widget.brief || popular ? const <String>[] : [for (final s in mine) if (s.offer.recent && s.state == FindState.done) networkName(s.source.platform)];
      if (hits.isEmpty && offers.isEmpty) {
        if (recent.isNotEmpty) out.add(_RecentNote(networks: {...recent}));
        continue;
      }
      out.add(_Header(
        text: findKindLabel(context, kind, popular: popular),
        onAll: widget.brief && hits.length > _brief && widget.onShowKind != null ? () => widget.onShowKind!(kind) : null,
      ));
      for (final s in offers) {
        out.add(_QuotaCard(slot: s, onSpend: (stars) => search.spend(s, stars: stars)));
      }
      if (hits.isEmpty) continue;
      if (kind == FindKinds.media && _grid) {
        out.add(_MediaGrid(hits: hits, search: search, onOpen: (f) => unawaited(_actions.open(context, f))));
        if (mine.any((s) => s.next.isNotEmpty)) out.add(_More(busy: mine.any((s) => s.loadingMore), onTap: () => mine.forEach(search.more)));
        continue;
      }
      final count = widget.brief ? _brief : (_shown[kind] ?? (widget.kinds.length == 1 ? 20 : _page));
      final shown = hits.take(count).toList();
      out.add(GlassSurface(
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
              FoundRow(key: ValueKey(_idOf(shown[i])), found: shown[i], search: search, query: q, busy: _opening == _idOf(shown[i]), onTap: () => unawaited(_open(_idOf(shown[i]), () => _actions.open(context, shown[i])))),
            ],
          ]),
        ),
      ));
      if (!widget.brief && (hits.length > shown.length || mine.any((s) => s.next.isNotEmpty))) {
        out.add(_More(
          busy: mine.any((s) => s.loadingMore),
          onTap: () {
            setState(() => _shown[kind] = count + 20);
            if (hits.length < count + 20) mine.forEach(search.more);
          },
        ));
      }
      if (recent.isNotEmpty) out.add(_RecentNote(networks: {...recent}));
    }
    final loading = slots.any((s) => s.state == FindState.loading);
    if (!any && loading) out.add(const _Skeleton());
    final failed = <String, List<FindSlot>>{};
    for (final s in slots) {
      if (s.state == FindState.failed) (failed[s.source.key] ??= []).add(s);
    }
    if (failed.isNotEmpty) out.add(_Failures(failed: failed.values.toList(), onRetry: (l) => l.forEach(search.retry)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out);
  }

  bool get _grid => const {'photo', 'video', 'gif'}.contains(search.media);
}

/// The words of a search among a found text, marked.
Widget markedText(BuildContext context, String text, String query, {int maxLines = 2, TextStyle? style}) {
  // Read in its own direction, set against the page's edge.
  final align = Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left;
  final dir = textDirectionOf(text);
  final words = [for (final w in query.replaceAll('#', ' ').split(RegExp(r'\s+'))) if (w.length > 1) RegExp.escape(w)];
  if (words.isEmpty) return Text(text, textDirection: dir, textAlign: align, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style);
  final spans = <TextSpan>[];
  var from = 0;
  for (final m in RegExp(words.join('|'), caseSensitive: false, unicode: true).allMatches(text)) {
    if (m.start > from) spans.add(TextSpan(text: text.substring(from, m.start)));
    spans.add(TextSpan(text: m[0], style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)));
    from = m.end;
  }
  spans.add(TextSpan(text: text.substring(from)));
  return Text.rich(TextSpan(children: spans, style: style), textDirection: dir, textAlign: align, maxLines: maxLines, overflow: TextOverflow.ellipsis);
}

/// One answer of a network.
class FoundRow extends StatefulWidget {
  const FoundRow({super.key, required this.found, required this.search, required this.query, required this.onTap, this.busy = false});
  final FoundAt found;
  final NetworkSearch search;
  final String query;
  final VoidCallback onTap;
  final bool busy;

  @override
  State<FoundRow> createState() => _FoundRowState();
}

class _FoundRowState extends State<FoundRow> {
  @override
  void initState() {
    super.initState();
    widget.search.adSeen(widget.found);
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.found.hit;
    final m = h.message;
    final api = widget.search.repo.api;
    final scheme = Theme.of(context).colorScheme;
    final quiet = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final title = m != null && h.where.isNotEmpty ? h.where : h.title;
    final by = m == null || m.sender.name.isEmpty || m.sender.name == title ? '' : (m.sender.me ? exploreText(context, 'You', 'شما') : m.sender.name);
    final facts = [
      if (h.handle.isNotEmpty && m == null) isolated(h.handle),
      if (h.members > 0) membersLine(context, h.kind, h.members, platform: widget.found.source.platform),
      if (m == null && h.kind == FindKinds.feeds && h.likes > 0) membersLine(context, h.kind, h.likes),
      if (h.where.isNotEmpty && m == null) isolated(h.where),
      if (h.text.isNotEmpty && m == null) isolated(h.text.replaceAll('\n', ' ')),
    ].join(' · ');
    final video = m?.kind == 'video';
    final still = m?.media != null && !video && (m!.kind == 'image' || m.media!.mime.startsWith('image/')) ? m.media!.url : (h.card?.picture ?? '');
    final picture = still.isEmpty ? null : api.mediaUrlNow(still);
    final said = m == null ? '' : (h.sensitive && m.body.isEmpty ? '' : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' '));
    return InkWell(
      onTap: widget.busy ? null : widget.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: m == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
          FoundAvatar(found: widget.found, api: api),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(title, textDirection: textDirectionOf(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                if (h.verified) Padding(padding: const EdgeInsetsDirectional.only(start: 4), child: Icon(Icons.verified_rounded, size: 14, color: scheme.primary, semanticLabel: exploreText(context, 'Verified', 'تأیید شده'))),
                if (h.suspicious) _Tag(h.warning == 'fake' ? exploreText(context, 'Fake', 'جعلی') : exploreText(context, 'Scam', 'کلاهبرداری'), scheme.error),
                if (h.sponsored) _Tag(exploreText(context, 'Sponsored', 'تبلیغ'), AppColors.warningOf(context)),
                if (m != null) ...[const SizedBox(width: 8), Text(foundWhen(context, m.ts), style: quiet)],
              ]),
              if (by.isNotEmpty) Text(by, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet.copyWith(fontWeight: FontWeight.w600)),
              if (said.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: SizedBox(width: double.infinity, child: markedText(context, said, widget.query, maxLines: 3, style: TextStyle(fontSize: 13, height: 1.35, color: scheme.onSurface)))),
              if (said.isEmpty && m?.media != null) Text([m!.media!.name, humanSize(m.media!.size)].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
              if (facts.isNotEmpty) Text(facts, maxLines: 2, overflow: TextOverflow.ellipsis, style: quiet.copyWith(height: 1.35)),
              if (h.sponsored && h.adInfo.isNotEmpty) Text(h.adInfo, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
              if (m != null && FoundCounts.any(h)) Padding(padding: const EdgeInsets.only(top: 5), child: FoundCounts(hit: h)),
            ]),
          ),
          if (picture != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(dimension: 58, child: Stack(fit: StackFit.expand, children: [
                  SensitiveCover(compact: true, covered: h.sensitive, child: FoundPicture(url: picture)),
                  if (video) const Center(child: PlayMark()),
                  if (h.album.length > 1)
                    PositionedDirectional(
                      end: 4,
                      bottom: 4,
                      child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text(countOf(context, h.album.length), style: const TextStyle(color: Colors.white, fontSize: 10))),
                    ),
                ])),
              ),
            )
          else if (_action(context) case final String label) ...[
            const SizedBox(width: 8),
            widget.busy
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : FilledButton.tonal(
                    onPressed: widget.onTap,
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 13), tapTargetSize: MaterialTapTargetSize.shrinkWrap, shape: const StadiumBorder(), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    child: Text(label),
                  ),
          ],
        ]),
      ),
    );
  }

  String? _action(BuildContext context) {
    final h = widget.found.hit;
    if (h.message != null) return null;
    if (h.joined || h.open == 'chat') return exploreText(context, 'Open', 'باز کردن');
    return switch (h.open) {
      'app' => exploreText(context, 'Launch', 'اجرا'),
      'peek' || 'page' => exploreText(context, 'View', 'دیدن'),
      'start' => exploreText(context, 'Message', 'پیام'),
      _ => null,
    };
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsetsDirectional.only(start: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.text, this.onAll});
  final String text;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 4, 6),
      child: Row(children: [
        Expanded(child: Text(text.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .8, color: scheme.onSurfaceVariant))),
        if (onAll != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onAll,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text(exploreText(context, 'Show all', 'همه'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.primary))),
          ),
      ]),
    );
  }
}

/// Says which networks have no search, so only their recent messages were looked at, and where the older ones are found.
class _RecentNote extends StatelessWidget {
  const _RecentNote({required this.networks});
  final Set<String> networks;

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('find-recent-note'),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          exploreText(context, 'From ${networks.join(', ')} only recent messages were searched. For older ones, open a chat and choose Search in its menu.',
              'از ${networks.map(isolated).join('، ')} فقط پیام‌های تازه جستجو شد. برای پیام‌های قدیمی‌تر، گفتگو را باز کنید و از منوی آن «جستجو» را بزنید.'),
          style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}

class _More extends StatelessWidget {
  const _More({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: busy
              ? const Padding(padding: EdgeInsets.all(12), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : TextButton(onPressed: onTap, child: Text(exploreText(context, 'Show more', 'بیشتر'))),
        ),
      );
}

/// Three quiet rows in the shape of the answers to come.
class _Skeleton extends StatelessWidget {
  const _Skeleton();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurface.withValues(alpha: .07);
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)));
    return Padding(
      key: const ValueKey('find-skeleton'),
      padding: const EdgeInsets.only(top: 16),
      child: GlassSurface(
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(children: [
            for (final w in const [150.0, 110.0, 180.0])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(children: [
                  Container(width: 40, height: 40, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(w, 11), const SizedBox(height: 8), bar(w * .7, 9)]),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// The networks that did not answer, each with why and a way to ask again. The rest of the page stands.
class _Failures extends StatelessWidget {
  const _Failures({required this.failed, required this.onRetry});
  final List<List<FindSlot>> failed;
  final ValueChanged<List<FindSlot>> onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now().millisecondsSinceEpoch;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(children: [
        for (final slots in failed)
          Builder(builder: (context) {
            final s = slots.first;
            final net = networkName(s.source.platform);
            final until = slots.map((x) => x.waitUntil).reduce((a, b) => a > b ? a : b);
            final why = until > now ? exploreText(context, '$net asked to wait until ${foundWhen(context, until)}.', '$net خواسته تا ${foundWhen(context, until)} صبر کنید.') : (s.error.trim().isEmpty ? exploreText(context, '$net did not answer.', '$net پاسخ نداد.') : '$net: ${s.error}');
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Row(children: [
                PlatformBadge(platform: s.source.platform, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(why, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant))),
                if (until <= now) TextButton(onPressed: () => onRetry(slots), child: Text(exploreText(context, 'Try again', 'دوباره'))),
              ]),
            );
          }),
      ]),
    );
  }
}

/// A search that uses up an allowance: what is left of it, and the button that spends one.
class _QuotaCard extends StatelessWidget {
  const _QuotaCard({required this.slot, required this.onSpend});
  final FindSlot slot;
  final ValueChanged<int> onSpend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = slot.quota!;
    final net = networkName(slot.source.platform);
    final out = !q.premium && q.left <= 0;
    final String line;
    if (q.premium) {
      line = exploreText(context, '$net does this search for its Premium accounts only. A #hashtag works for everyone.', '$net این جستجو را فقط برای حساب‌های پریمیوم انجام می‌دهد. #هشتگ برای همه کار می‌کند.');
    } else if (out) {
      final when = foundWhen(context, q.resetAt);
      line = exploreText(context, 'Today’s free searches are used up.${when.isEmpty ? '' : ' More at $when.'} A #hashtag is always free.', 'جستجوهای رایگان امروز تمام شد.${when.isEmpty ? '' : ' از $when دوباره.'} #هشتگ همیشه رایگان است.');
    } else {
      line = exploreText(context, '${countOf(context, q.left)} of ${countOf(context, q.total)} free searches left today', '${countOf(context, q.left)} از ${countOf(context, q.total)} جستجوی رایگان امروز مانده');
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassSurface(
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            PlatformBadge(platform: slot.source.platform, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(exploreText(context, 'Every public channel on $net', 'همه‌ی کانال‌های عمومی $net'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(line, style: TextStyle(fontSize: 11.5, height: 1.35, color: scheme.onSurfaceVariant)),
              ]),
            ),
            if (!q.premium && (!out || q.stars > 0)) ...[
              const SizedBox(width: 8),
              FilledButton.tonal(
                key: const ValueKey('find-spend'),
                onPressed: () async {
                  if (!out) return onSpend(0);
                  if (await confirmStars(context, slot)) onSpend(q.stars);
                },
                style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 14), tapTargetSize: MaterialTapTargetSize.shrinkWrap, shape: const StadiumBorder()),
                child: out ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.star_rounded, size: 16), const SizedBox(width: 4), Text(countOf(context, q.stars))]) : Text(exploreText(context, 'Search', 'جستجو')),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _MediaGrid extends StatelessWidget {
  const _MediaGrid({required this.hits, required this.search, required this.onOpen});
  final List<FoundAt> hits;
  final NetworkSearch search;
  final ValueChanged<FoundAt> onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: (box.maxWidth / 130).floor().clamp(3, 6), mainAxisSpacing: 4, crossAxisSpacing: 4),
          itemCount: hits.length,
          itemBuilder: (context, i) => _tile(context, hits[i]),
        ),
      );

  Widget _tile(BuildContext context, FoundAt f) {
    final scheme = Theme.of(context).colorScheme;
    final m = f.hit.message!;
    final media = m.media;
    final still = media != null && media.mime.startsWith('image/');
    final url = still ? search.repo.api.mediaUrlNow(media.url) : null;
    return Semantics(
      button: true,
      label: '${f.hit.where} ${m.body}'.trim(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: scheme.surfaceContainerHighest,
          child: InkWell(
            onTap: () => onOpen(f),
            child: Stack(fit: StackFit.expand, children: [
              SensitiveCover(
                compact: true,
                covered: f.hit.sensitive,
                child: url != null
                    ? FoundPicture(url: url)
                    : Center(child: Icon(search.media == 'photo' ? Icons.image_outlined : Icons.play_circle_fill_rounded, size: 34, color: scheme.primary)),
              ),
              PositionedDirectional(start: 4, bottom: 4, child: NetworkMark(network: f.source.platform, size: 16)),
              if ((media?.durationMs ?? 0) > 0)
                PositionedDirectional(
                  end: 5,
                  bottom: 5,
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text(durationLabel(media!.durationMs), style: const TextStyle(color: Colors.white, fontSize: 10))),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The small choices of a search: which media, or which order.
class FindFilters extends StatelessWidget {
  const FindFilters({super.key, required this.search});
  final NetworkSearch search;

  @override
  Widget build(BuildContext context) {
    final offers = [for (final s in search.sourcesOf(search.kinds)) for (final o in s.offers) if (search.kinds.contains(o.kind)) o];
    if (search.kinds.length != 1) return const SizedBox.shrink();
    const order = ['photo', 'video', 'gif', 'file', 'link', 'music', 'voice'];
    final media = [for (final m in order) if (offers.any((o) => o.media.contains(m))) m];
    final sorts = [for (final s in const ['latest', 'top']) if (offers.any((o) => o.sorts.contains(s))) s];
    if (search.kinds.first == FindKinds.media && media.length > 1) {
      return _row(context, [for (final m in media) (_mediaLabel(context, m), search.media == m, () => search.setMedia(m))]);
    }
    if (sorts.length > 1) {
      final now = search.sort.isEmpty ? 'latest' : search.sort;
      return _row(context, [for (final s in sorts) (s == 'top' ? exploreText(context, 'Top', 'برترین‌ها') : exploreText(context, 'Latest', 'تازه‌ترین'), now == s, () => search.setSort(s))]);
    }
    return const SizedBox.shrink();
  }

  Widget _row(BuildContext context, List<(String, bool, VoidCallback)> items) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SegmentedTabBar(
          compact: true,
          width: double.infinity,
          labels: [for (final i in items) i.$1],
          selectedIndex: items.indexWhere((i) => i.$2).clamp(0, items.length - 1),
          onTap: (i) => items[i].$3(),
        ),
      );
}

/// Messages this device keeps that match, from every messenger, the encrypted ones too.
class KeptSection extends StatelessWidget {
  const KeptSection({super.key, required this.search, required this.dependencies, required this.query, this.brief = false, this.onAll});
  final NetworkSearch search;
  final AppDependencies dependencies;
  final String query;
  final bool brief;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final all = search.kept;
    if (all.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final shown = brief ? all.take(3).toList() : all;
    final quiet = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final actions = FoundActions(dependencies, search);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Header(text: exploreText(context, 'Messages on this device', 'پیام‌های روی این دستگاه'), onAll: brief && all.length > 3 ? onAll : null),
      GlassSurface(
        borderRadius: AppShape.borderRadius(context, 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
              _row(context, shown[i], actions, quiet),
            ],
          ]),
        ),
      ),
      if (!brief) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(exploreText(context, 'Only messages this device has already loaded. Nothing was sent anywhere to find them.', 'فقط پیام‌هایی که این دستگاه پیش‌تر گرفته است. برای یافتن آن‌ها چیزی به جایی فرستاده نشد.'), style: quiet)),
    ]);
  }

  Widget _row(BuildContext context, KeptMessage k, FoundActions actions, TextStyle quiet) {
    final chat = search.repo.chat(k.chatId);
    if (chat == null) return const SizedBox.shrink();
    final m = k.message;
    final by = chat.kind == 'dm' && !m.sender.me ? '' : (m.sender.me ? exploreText(context, 'You', 'شما') : m.sender.name);
    final text = m.body.isEmpty ? (m.media?.name ?? '') : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' ');
    return InkWell(
      onTap: () => unawaited(actions.openKept(context, k)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox.square(
            dimension: 41,
            child: Stack(children: [
              ProfileAvatar(name: chat.title, id: chat.id, url: chat.avatar.isEmpty ? null : search.repo.api.mediaUrlNow(chat.avatar), radius: 19),
              PositionedDirectional(end: 0, bottom: 0, child: NetworkMark(network: chat.platform, size: 15)),
            ]),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(chat.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                Text(foundWhen(context, m.ts), style: quiet),
              ]),
              SizedBox(width: double.infinity, child: markedText(context, by.isEmpty ? text : '$by: $text', query, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),),
            ]),
          ),
        ]),
      ),
    );
  }
}
