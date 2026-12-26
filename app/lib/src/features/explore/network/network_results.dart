import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/design_palette.dart';
import '../../../data/models/messenger_find.dart';
import '../../../shared/widgets/design/line_icon.dart';
import '../../../shared/widgets/design/page_parts.dart';
import '../../../shared/widgets/profile_menu.dart' show openMessengerSettings;
import '../../bridges/chat/media_view.dart' show durationLabel, humanSize;
import '../../bridges/network_mark.dart';
import '../../bridges/platform_traits.dart';
import '../explore_text.dart';
import 'found_actions.dart';
import 'found_sheets.dart';
import 'network_search.dart';

String findKindLabel(BuildContext context, String kind, {bool popular = false}) => switch (kind) {
      FindKinds.people => exploreText(context, 'People', 'افراد'),
      FindKinds.channels => popular ? exploreText(context, 'Popular channels', 'کانال‌های محبوب') : exploreText(context, 'Channels', 'کانال‌ها'),
      FindKinds.groups => exploreText(context, 'Groups', 'گروه‌ها'),
      FindKinds.servers => popular ? exploreText(context, 'Popular servers', 'سرورهای محبوب') : exploreText(context, 'Servers', 'سرورها'),
      FindKinds.joined => exploreText(context, 'Your servers', 'سرورهای شما'),
      FindKinds.bots => exploreText(context, 'Bots', 'ربات‌ها'),
      FindKinds.apps => popular ? exploreText(context, 'Popular mini apps', 'مینی‌اپ‌های محبوب') : exploreText(context, 'Mini apps', 'مینی‌اپ‌ها'),
      FindKinds.feeds => popular ? exploreText(context, 'Popular feeds', 'فیدهای محبوب') : exploreText(context, 'Feeds', 'فیدها'),
      FindKinds.packs => exploreText(context, 'Starter packs', 'بسته‌های آغازین'),
      FindKinds.posts => exploreText(context, 'Public posts', 'پست‌های عمومی'),
      FindKinds.messages => exploreText(context, 'Messages', 'پیام‌ها'),
      FindKinds.media => exploreText(context, 'Media', 'رسانه'),
      _ => kind,
    };

String mediaKindLabel(BuildContext context, String m) => switch (m) {
      'photo' => exploreText(context, 'Photos', 'عکس'),
      'video' => exploreText(context, 'Videos', 'ویدیو'),
      'gif' => exploreText(context, 'GIFs', 'گیف'),
      'file' => exploreText(context, 'Files', 'فایل'),
      'link' => exploreText(context, 'Links', 'پیوند'),
      'music' => exploreText(context, 'Music', 'موسیقی'),
      'voice' => exploreText(context, 'Voice', 'صدا'),
      _ => m,
    };

String networkOf(FindSource s) => networkName(s.platform);

/// The names of the first two of [on], and how many more there are.
String sourcesLine(BuildContext context, List<FindSource> on) {
  final names = [for (final s in on.take(2)) s.login.isNotEmpty && s.name.isNotEmpty ? s.name : networkName(s.platform)];
  final more = on.length - names.length;
  return more > 0 ? exploreText(context, '${names.join(', ')} and $more more', '${names.map(isolated).join('، ')} و ${countOf(context, more)} شبکه‌ی دیگر') : names.map(isolated).join(exploreText(context, ' and ', ' و '));
}

/// Asks before a search the network may hold against the account.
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
          String kinds(FindSource s, bool risky) => [for (final o in s.offers) if (o.risky == risky) findKindLabel(context, o.kind)].join(exploreText(context, ', ', '، '));
          final quiet = AppRow.subtitleStyle(context);
          Widget row(FindSource s, {required bool risky}) {
            final on = risky ? search.isCareful(s) && search.isOn(s) : search.isOn(s);
            Future<void> set(bool v) async {
              if (!risky) return search.setOn(s, v);
              if (v && !await _agreeToRisk(context, s)) return;
              search.setCareful(s, v);
              if (!v && s.onlyRisky) search.setOn(s, false);
            }

            final net = networkName(s.platform);
            final own = risky && !s.onlyRisky;
            return MergeSemantics(
              child: AppRow(
                key: ValueKey('find-source-${s.key}${own ? '-careful' : ''}'),
                leading: own ? const IconTile(LineIcons.warning, warning: true) : PlatformBadge(platform: s.platform, size: AppMetrics.avatar),
                title: own ? kinds(s, true) : (s.name == net ? net : '$net · ${s.name}'),
                subtitle: Text(risky ? '${own ? '' : '${kinds(s, true)}. '}${exploreText(context, 'May get your account limited', 'ممکن است حساب شما را محدود کند')}' : kinds(s, false), maxLines: 2, overflow: TextOverflow.ellipsis, style: quiet),
                onTap: () => unawaited(set(!on)),
                end: Switch(value: on, onChanged: (v) => unawaited(set(v))),
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(AppMetrics.gutter, 0, AppMetrics.gutter, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(exploreText(context, 'Where to search', 'کجا جستجو شود'), style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(exploreText(context, 'Your words go to a network only when you press Search.', 'نوشته‌ی شما فقط وقتی جستجو را بزنید به شبکه‌ها می‌رود.'), style: quiet),
                ]),
              ),
              ListCard(children: [
                for (final s in search.sources) ...[
                  if (!s.onlyRisky) row(s, risky: false),
                  if (s.offers.any((o) => o.risky)) row(s, risky: true),
                ],
              ]),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: AppText.body)),
                onPressed: () {
                  final root = Navigator.of(context, rootNavigator: true).context;
                  Navigator.of(context).pop();
                  unawaited(openMessengerSettings(root, dependencies));
                },
                icon: const LineIcon(LineIcons.plus, size: 20),
                label: Text(exploreText(context, 'Connect a messenger', 'اتصال پیام‌رسان')),
              ),
            ]),
          );
        },
      );
}

/// The words of a search among a found text, marked. In one line, a text whose first match stands far in is cut before it, so
/// the match is always seen.
Widget markedText(BuildContext context, String text, String query, {int maxLines = 2, TextStyle? style}) {
  final words = _wordsOf(query);
  if (maxLines == 1 && words != null) {
    final at = text.indexOf(words);
    if (at > 28) text = '…${text.substring(text.lastIndexOf(' ', at - 12).clamp(0, at)).trimLeft()}';
  }
  // Read in its own direction, set against the page's edge.
  final align = Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left;
  return Text.rich(markedSpan(context, text, query, style: style), textDirection: textDirectionOf(text), textAlign: align, maxLines: maxLines, overflow: TextOverflow.ellipsis);
}

RegExp? _wordsOf(String query) {
  final words = [for (final w in query.replaceAll('#', ' ').split(RegExp(r'\s+'))) if (w.length > 1) RegExp.escape(w)];
  return words.isEmpty ? null : RegExp(words.join('|'), caseSensitive: false, unicode: true);
}

TextSpan markedSpan(BuildContext context, String text, String query, {TextStyle? style}) {
  final words = _wordsOf(query);
  if (words == null) return TextSpan(text: text, style: style);
  final mark = TextStyle(color: context.palette.accentText, fontWeight: FontWeight.w700);
  final spans = <TextSpan>[];
  var from = 0;
  for (final m in words.allMatches(text)) {
    if (m.start > from) spans.add(TextSpan(text: text.substring(from, m.start)));
    spans.add(TextSpan(text: m[0], style: mark));
    from = m.end;
  }
  spans.add(TextSpan(text: text.substring(from)));
  return TextSpan(children: spans, style: style);
}

/// One answer of a network.
class FoundRow extends StatefulWidget {
  const FoundRow({super.key, required this.found, required this.actions, required this.query, required this.onTap, this.brief = false, this.busy = false});
  final FoundAt found;
  final FoundActions actions;
  final String query;
  final VoidCallback onTap;

  /// One line of a post's text and no counts, for a list of more than posts.
  final bool brief;
  final bool busy;

  @override
  State<FoundRow> createState() => _FoundRowState();
}

class _FoundRowState extends State<FoundRow> {
  NetworkSearch get _search => widget.actions.search;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _search.adSeen(widget.found);
  }

  Future<void> _do(Future<void> Function() act) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      await act();
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _search.deeds, builder: (context, _) => _row(context));

  Widget _row(BuildContext context) {
    final h = widget.found.hit;
    final m = h.message;
    final api = _search.repo.api;
    final p = context.palette;
    final quiet = AppRow.subtitleStyle(context);
    final title = m != null && h.where.isNotEmpty ? h.where : h.title;
    final by = m == null || m.sender.name.isEmpty || m.sender.name == title ? '' : (m.sender.me ? exploreText(context, 'You', 'شما') : m.sender.name);
    final facts = [
      if (h.handle.isNotEmpty && m == null && h.kind == FindKinds.people) isolated(h.handle),
      if (h.members > 0) membersLine(context, h.kind, h.members, platform: widget.found.source.platform),
      if (m == null && h.kind == FindKinds.feeds && h.likes > 0) membersLine(context, h.kind, h.likes),
      if (h.where.isNotEmpty && m == null) isolated(h.where),
      // How many are in it says enough; without that, what it is about does.
      if (h.text.isNotEmpty && m == null && h.members <= 0) isolated(h.text.replaceAll('\n', ' ')),
      if (h.handle.isNotEmpty && m == null && h.kind != FindKinds.people) isolated(h.handle),
    ].join(' · ');
    final video = m?.kind == 'video';
    final still = m?.media != null && !video && (m!.kind == 'image' || m.media!.mime.startsWith('image/')) ? m.media!.url : (h.card?.picture ?? '');
    final picture = still.isEmpty || widget.brief ? null : api.mediaUrlNow(still);
    var said = m == null ? '' : (h.sensitive && m.body.isEmpty ? '' : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' '));
    if (said.isEmpty && m?.media != null) said = [m!.media!.name, humanSize(m.media!.size)].where((s) => s.isNotEmpty).join(' · ');
    if (said.isNotEmpty && by.isNotEmpty) said = '$by: $said';
    final long = m != null && !widget.brief;
    return AppRow(
      onTap: widget.busy ? null : widget.onTap,
      title: title,
      titleSpan: markedSpan(context, title, widget.query),
      titleDirection: textDirectionOf(title),
      leading: FoundAvatar(found: widget.found, api: api),
      mark: h.verified || h.suspicious || h.sponsored
          ? Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
              if (h.verified) VerifiedMark(label: exploreText(context, 'Verified', 'تأیید شده')),
              if (h.suspicious) _Tag(h.warning == 'fake' ? exploreText(context, 'Fake', 'جعلی') : exploreText(context, 'Scam', 'کلاهبرداری'), p.danger),
              if (h.sponsored) _Tag(exploreText(context, 'Sponsored', 'تبلیغ'), p.onWarningSoft),
            ])
          : null,
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (said.isNotEmpty) markedText(context, said, widget.query, maxLines: long ? 3 : 1, style: quiet),
        if (facts.isNotEmpty) Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
        if (h.sponsored && h.adInfo.isNotEmpty) Text(h.adInfo, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
        if (long && FoundCounts.any(h)) Padding(padding: const EdgeInsets.only(top: 4), child: FoundCounts(hit: h)),
      ]),
      time: m == null ? '' : foundWhen(context, m.ts),
      end: picture != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppShape.control),
              child: SizedBox.square(
                dimension: 56,
                child: Stack(fit: StackFit.expand, children: [
                  SensitiveCover(compact: true, covered: h.sensitive, child: FoundPicture(url: picture)),
                  if (video) const Center(child: PlayMark()),
                  if (h.album.length > 1) PositionedDirectional(end: 4, bottom: 4, child: _OnPicture(countOf(context, h.album.length))),
                ]),
              ),
            )
          : _button(context),
    );
  }

  /// Only for what a tap on the row does not do.
  Widget? _button(BuildContext context) {
    final f = widget.found, h = f.hit;
    if (widget.busy) return const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2));
    if (h.message != null) return null;
    RowButton button(String label, Future<void> Function() act) => RowButton(label: label, busy: _acting, onPressed: () => unawaited(_do(act)));
    if (_search.deeds.isIn(f)) return null;
    if (FoundActions.canJoin(f)) return button(exploreText(context, 'Join', 'عضویت'), () => widget.actions.join(context, f));
    if (h.can.contains(FoundActs.follow) && f.source.login.isNotEmpty) {
      return button(_search.deeds.did(f, FoundActs.follow) ? exploreText(context, 'Following', 'دنبال می‌کنید') : exploreText(context, 'Follow', 'دنبال کردن'), () => widget.actions.act(context, f, FoundActs.follow));
    }
    if (h.open == 'app') return button(exploreText(context, 'Launch', 'اجرا'), () async => widget.onTap());
    if (h.open == 'start') return button(exploreText(context, 'Message', 'پیام'), () async => widget.onTap());
    return null;
  }
}

/// A short word over a picture's corner.
class _OnPicture extends StatelessWidget {
  const _OnPicture(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(AppShape.control)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: AppText.small)),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(AppShape.control)),
        child: Text(text, style: TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w700, color: color)),
      );
}

/// Says which networks have no search, so only their recent messages were looked at, and where the older ones are found.
class RecentNote extends StatelessWidget {
  const RecentNote({super.key, required this.networks});
  final Set<String> networks;

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('find-recent-note'),
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
        child: Text(
          exploreText(context, 'In ${networks.join(', ')} only recent messages were searched. For older ones, open a chat and choose Search in its menu.',
              'در ${networks.map(isolated).join('، ')} فقط پیام‌های تازه جستجو شد. برای پیام‌های قدیمی‌تر، گفتگو را باز کنید و از منوی آن «جستجو» را بزنید.'),
          style: AppRow.subtitleStyle(context),
        ),
      );
}

class ShowMore extends StatelessWidget {
  const ShowMore({super.key, required this.busy, required this.onTap});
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
class RowSkeleton extends StatelessWidget {
  const RowSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.palette.track;
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(h / 2)));
    return Padding(
      key: const ValueKey('find-skeleton'),
      padding: const EdgeInsets.only(top: 16),
      child: ListCard(children: [
        for (final w in const [150.0, 110.0, 180.0])
          SizedBox(
            height: AppMetrics.row,
            child: Row(children: [
              const SizedBox(width: 12),
              Container(width: AppMetrics.avatar, height: AppMetrics.avatar, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14))),
              const SizedBox(width: AppMetrics.rowGap),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [bar(w, 11), const SizedBox(height: 8), bar(w * .7, 9)]),
            ]),
          ),
      ]),
    );
  }
}

/// The networks that did not answer, each with why and a way to ask again. The rest of the page stands.
class FindFailures extends StatelessWidget {
  const FindFailures({super.key, required this.failed, required this.onRetry});
  final List<List<FindSlot>> failed;
  final ValueChanged<List<FindSlot>> onRetry;

  @override
  Widget build(BuildContext context) {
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
                Expanded(child: Text(why, style: AppRow.subtitleStyle(context))),
                if (until <= now) TextButton(onPressed: () => onRetry(slots), child: Text(exploreText(context, 'Try again', 'دوباره'))),
              ]),
            );
          }),
      ]),
    );
  }
}

/// A search that uses up an allowance: what is left of it, and the button that spends one.
class QuotaCard extends StatelessWidget {
  const QuotaCard({super.key, required this.slot, required this.onSpend});
  final FindSlot slot;
  final ValueChanged<int> onSpend;

  @override
  Widget build(BuildContext context) {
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
      child: ListCard(children: [
        AppRow(
          leading: PlatformBadge(platform: slot.source.platform, size: AppMetrics.avatar),
          title: exploreText(context, 'All public channels', 'همه‌ی کانال‌های عمومی'),
          subtitle: Text(line, style: AppRow.subtitleStyle(context)),
          end: q.premium || (out && q.stars <= 0)
              ? null
              : RowButton(
                  key: const ValueKey('find-spend'),
                  label: out ? '★ ${countOf(context, q.stars)}' : exploreText(context, 'Search', 'جستجو'),
                  onPressed: () async {
                    if (!out) return onSpend(0);
                    if (await confirmStars(context, slot)) onSpend(q.stars);
                  },
                ),
        ),
      ]),
    );
  }
}

class FoundMediaGrid extends StatelessWidget {
  const FoundMediaGrid({super.key, required this.hits, required this.search, required this.onOpen});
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
                  child: _OnPicture(localDigits(context, durationLabel(media!.durationMs))),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

