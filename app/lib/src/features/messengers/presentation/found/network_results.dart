import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/format_bytes.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/pack_switch.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../chat/media_view.dart' show durationLabel;
import '../network_mark.dart';
import '../platform_traits.dart';
import 'found_actions.dart';
import 'found_sheets.dart';
import 'network_search.dart';

String findKindLabel(BuildContext context, String kind, {bool popular = false}) => switch (kind) {
  FindKinds.people => inlineText(context, 'People', 'افراد'),
  FindKinds.channels =>
    popular ? inlineText(context, 'Popular channels', 'کانال‌های محبوب') : inlineText(context, 'Channels', 'کانال‌ها'),
  FindKinds.groups => inlineText(context, 'Groups', 'گروه‌ها'),
  FindKinds.servers =>
    popular ? inlineText(context, 'Popular servers', 'سرورهای محبوب') : inlineText(context, 'Servers', 'سرورها'),
  FindKinds.joined => inlineText(context, 'Your servers', 'سرورهای شما'),
  FindKinds.bots => inlineText(context, 'Bots', 'ربات‌ها'),
  FindKinds.apps =>
    popular
        ? inlineText(context, 'Popular mini apps', 'مینی‌اپ‌های محبوب')
        : inlineText(context, 'Mini apps', 'مینی‌اپ‌ها'),
  FindKinds.feeds =>
    popular ? inlineText(context, 'Popular feeds', 'فیدهای محبوب') : inlineText(context, 'Feeds', 'فیدها'),
  FindKinds.packs => inlineText(context, 'Starter packs', 'بسته‌های آغازین'),
  FindKinds.posts => inlineText(context, 'Public posts', 'پست‌های عمومی'),
  FindKinds.messages => inlineText(context, 'Messages', 'پیام‌ها'),
  FindKinds.media => inlineText(context, 'Media', 'رسانه'),
  _ => kind,
};

String mediaKindLabel(BuildContext context, String m) => switch (m) {
  'photo' => inlineText(context, 'Photos', 'عکس'),
  'video' => inlineText(context, 'Videos', 'ویدیو'),
  'gif' => inlineText(context, 'GIFs', 'گیف'),
  'file' => inlineText(context, 'Files', 'فایل'),
  'link' => inlineText(context, 'Links', 'پیوند'),
  'music' => inlineText(context, 'Music', 'موسیقی'),
  'voice' => inlineText(context, 'Voice', 'صدا'),
  _ => m,
};

String networkOf(FindSource s) => networkName(s.platform);

/// The names of the first two of [on], and how many more there are.
String sourcesLine(BuildContext context, List<FindSource> on) {
  final names = [
    for (final s in on.take(2)) s.login.isNotEmpty && s.name.isNotEmpty ? s.name : networkName(s.platform),
  ];
  final more = on.length - names.length;
  return more > 0
      ? inlineText(
          context,
          '${names.join(', ')} and $more more',
          '${names.map(isolated).join('، ')} و ${countOf(context, more)} شبکه‌ی دیگر',
        )
      : names.map(isolated).join(inlineText(context, ' and ', ' و '));
}

/// Asks before a search the network may hold against the account.
Future<bool> _agreeToRisk(BuildContext context, FindSource s) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) {
        final net = networkName(s.platform);
        return AlertDialog(
          icon: const Icon(AppIcons.shield),
          title: Text(inlineText(c, 'Search $net from here?', 'از اینجا در $net جستجو شود؟')),
          content: Text(
            inlineText(
              c,
              '$net does not allow other apps to search with your account, and may limit or suspend it. Turn this on only if you accept that.',
              '$net اجازه نمی‌دهد برنامه‌های دیگر با حساب شما جستجو کنند و ممکن است حساب را محدود یا مسدود کند. فقط اگر این را می‌پذیرید روشن کنید.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(inlineText(c, 'Leave it off', 'خاموش بماند')),
            ),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(inlineText(c, 'Turn on', 'روشن شود'))),
          ],
        );
      },
    ) ??
    false;

/// Which networks are searched and for what, with the risky searches apart.
class SourcesSheet extends StatelessWidget {
  const SourcesSheet({super.key, required this.search});
  final NetworkSearch search;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: search,
    builder: (context, _) {
      String kinds(FindSource s, bool risky) => [
        for (final o in s.offers)
          if (o.risky == risky) findKindLabel(context, o.kind),
      ].join(inlineText(context, ', ', '، '));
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
            leading: own
                ? const IconTile(AppIcons.warning, warning: true)
                : PlatformBadge(platform: s.platform, size: context.metrics.avatar),
            title: own ? kinds(s, true) : (s.name == net ? net : '$net · ${s.name}'),
            subtitle: Text(
              risky
                  ? '${own ? '' : '${kinds(s, true)}. '}${inlineText(context, 'May get your account limited', 'ممکن است حساب شما را محدود کند')}'
                  : kinds(s, false),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: quiet,
            ),
            onTap: () => unawaited(set(!on)),
            end: PackSwitch(value: on, onChanged: (v) => unawaited(set(v))),
          ),
        );
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(context.metrics.gutter, 0, context.metrics.gutter, context.space(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetTitle(
              inlineText(context, 'Where to search', 'کجا جستجو شود'),
              text: inlineText(
                context,
                'Your words go to a network only when you press Search.',
                'نوشته‌ی شما فقط وقتی جستجو را بزنید به شبکه‌ها می‌رود.',
              ),
            ),
            ListCard(
              children: [
                for (final s in search.sources) ...[
                  if (!s.onlyRisky) row(s, risky: false),
                  if (s.offers.any((o) => o.risky)) row(s, risky: true),
                ],
              ],
            ),
            SizedBox(height: context.space(12)),
            WideButton(
              icon: AppIcons.plus,
              label: inlineText(context, 'Connect a messenger', 'اتصال پیام‌رسان'),
              onPressed: () {
                final root = Navigator.of(context, rootNavigator: true).context;
                Navigator.of(context).pop();
                unawaited(AppRoutes.current.openMessengerSettings(root));
              },
            ),
          ],
        ),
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
  return Text.rich(
    markedSpan(context, text, query, style: style),
    textDirection: textDirectionOf(text),
    textAlign: align,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
  );
}

RegExp? _wordsOf(String query) {
  final words = [
    for (final w in query.replaceAll('#', ' ').split(RegExp(r'\s+')))
      if (w.length > 1) RegExp.escape(w),
  ];
  return words.isEmpty ? null : RegExp(words.join('|'), caseSensitive: false, unicode: true);
}

TextSpan markedSpan(BuildContext context, String text, String query, {TextStyle? style}) {
  final words = _wordsOf(query);
  if (words == null) return TextSpan(text: text, style: style);
  final mark = TextStyle(color: context.palette.accentText, fontWeight: context.weight(700));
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
  const FoundRow({
    super.key,
    required this.found,
    required this.actions,
    required this.query,
    required this.onTap,
    this.brief = false,
    this.busy = false,
  });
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
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _search.deeds, builder: (context, _) => _row(context));

  Widget _row(BuildContext context) {
    final h = widget.found.hit;
    final m = h.message;
    final api = _search.repo.api;
    final p = context.palette;
    final quiet = AppRow.subtitleStyle(context);
    final title = m != null && h.where.isNotEmpty ? h.where : h.title;
    final by = m == null || m.sender.name.isEmpty || m.sender.name == title
        ? ''
        : (m.sender.me ? inlineText(context, 'You', 'شما') : m.sender.name);
    final facts = [
      if (h.handle.isNotEmpty && m == null && h.kind == FindKinds.people) isolated(h.handle),
      if (h.members > 0) membersLine(context, h.kind, h.members, platform: widget.found.source.platform),
      if (m == null && h.kind == FindKinds.feeds && h.likes > 0) membersLine(context, h.kind, h.likes),
      if (h.where.isNotEmpty && m == null) isolated(h.where),
      // How many are in it says enough; without that, what it is about does.
      if (h.text.isNotEmpty && m == null && h.members <= 0) isolated(h.text.replaceAll('\n', ' ')),
      if (h.handle.isNotEmpty && m == null && h.members <= 0 && h.kind != FindKinds.people) isolated(h.handle),
    ].join(' · ');
    final video = m?.kind == 'video';
    final still = m?.media != null && !video && (m!.kind == 'image' || m.media!.mime.startsWith('image/'))
        ? m.media!.url
        : (h.card?.picture ?? '');
    final picture = still.isEmpty || widget.brief ? null : api.mediaUrl(still);
    var said = m == null ? '' : (h.sensitive && m.body.isEmpty ? '' : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' '));
    if (said.isEmpty && m?.media != null) {
      said = [m!.media!.name, sizeLabel(m.media!.size)].where((s) => s.isNotEmpty).join(' · ');
    }
    if (said.isNotEmpty && by.isNotEmpty) said = '$by: $said';
    final long = m != null && !widget.brief;
    return AppRow(
      onTap: widget.busy ? null : widget.onTap,
      title: title,
      titleSpan: markedSpan(context, title, widget.query),
      titleDirection: textDirectionOf(title),
      leading: FoundAvatar(found: widget.found, api: api),
      mark: h.verified || h.suspicious || h.sponsored
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: context.space(5),
              children: [
                if (h.verified) VerifiedMark(label: inlineText(context, 'Verified', 'تأیید شده')),
                if (h.suspicious)
                  _Tag(
                    h.warning == 'fake'
                        ? inlineText(context, 'Fake', 'جعلی')
                        : inlineText(context, 'Scam', 'کلاهبرداری'),
                    p.danger,
                  ),
                if (h.sponsored) _Tag(inlineText(context, 'Sponsored', 'تبلیغ'), p.onWarningSoft),
              ],
            )
          : null,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (said.isNotEmpty) markedText(context, said, widget.query, maxLines: long ? 3 : 1, style: quiet),
          if (facts.isNotEmpty) Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
          if (h.sponsored && h.adInfo.isNotEmpty)
            Text(h.adInfo, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet),
          if (long && FoundCounts.any(h))
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 4)),
              child: FoundCounts(hit: h),
            ),
        ],
      ),
      time: m == null ? '' : foundWhen(context, m.ts),
      end: picture != null
          ? CornerClip(
              corners: context.corners(AppShape.control),
              child: SizedBox.square(
                dimension: 56,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SensitiveCover(
                      compact: true,
                      covered: h.sensitive,
                      child: FoundPicture(url: picture),
                    ),
                    if (video) const Center(child: PlayMark()),
                    if (h.album.length > 1)
                      PositionedDirectional(end: 4, bottom: 4, child: _OnPicture(countOf(context, h.album.length))),
                  ],
                ),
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
    RowButton button(String label, Future<void> Function() act) =>
        RowButton(label: label, busy: _acting, onPressed: () => unawaited(_do(act)));
    if (_search.deeds.isIn(f)) return const RowArrow();
    if (FoundActions.canJoin(f)) {
      return button(inlineText(context, 'Join', 'عضویت'), () => widget.actions.join(context, f));
    }
    if (h.can.contains(FoundActs.follow) && f.source.login.isNotEmpty) {
      return button(
        _search.deeds.did(f, FoundActs.follow)
            ? inlineText(context, 'Following', 'دنبال می‌کنید')
            : inlineText(context, 'Follow', 'دنبال کردن'),
        () => widget.actions.act(context, f, FoundActs.follow),
      );
    }
    if (h.open == 'app') return button(inlineText(context, 'Launch', 'اجرا'), () async => widget.onTap());
    if (h.open == 'start') return button(inlineText(context, 'Message', 'پیام'), () async => widget.onTap());
    return null;
  }
}

/// A short word over a picture's corner.
class _OnPicture extends StatelessWidget {
  const _OnPicture(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 5)),
    decoration: ShapeDecoration(color: Colors.black54, shape: context.style.shapeOf(context.corners(AppShape.control))),
    child: Text(
      text,
      style: TextStyle(color: Colors.white, fontSize: context.text.small),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
    decoration: ShapeDecoration(
      color: color.withValues(alpha: .14),
      shape: context.style.shapeOf(context.corners(AppShape.control)),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700), color: color),
    ),
  );
}

/// Says which networks have no search, so only their recent messages were looked at, and where the older ones are found.
class RecentNote extends StatelessWidget {
  const RecentNote({super.key, required this.networks});
  final Set<String> networks;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('find-recent-note'),
    padding: context.insets(const EdgeInsets.fromLTRB(4, 10, 4, 0)),
    child: Text(
      inlineText(
        context,
        'In ${networks.join(', ')} only recent messages were searched. For older ones, open a chat and choose Search in its menu.',
        'در ${networks.map(isolated).join('، ')} فقط پیام‌های تازه جستجو شد. برای پیام‌های قدیمی‌تر، گفتگو را باز کنید و از منوی آن «جستجو» را بزنید.',
      ),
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
      padding: context.insets(const EdgeInsets.only(top: 6)),
      child: busy
          ? Padding(
              padding: context.insets(const EdgeInsets.all(12)),
              child: const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : TextButton(onPressed: onTap, child: Text(inlineText(context, 'Show more', 'بیشتر'))),
    ),
  );
}

/// Three quiet rows in the shape of the answers to come.
class RowSkeleton extends StatelessWidget {
  const RowSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.palette.track;
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: ShapeDecoration(color: c, shape: context.style.shape(h / 2)),
    );
    return Padding(
      key: const ValueKey('find-skeleton'),
      padding: context.insets(const EdgeInsets.only(top: 16)),
      child: ListCard(
        children: [
          for (final w in const [150.0, 110.0, 180.0])
            SizedBox(
              height: context.metrics.row,
              child: Row(
                children: [
                  SizedBox(width: context.space(12)),
                  Container(
                    width: context.metrics.avatar,
                    height: context.metrics.avatar,
                    decoration: ShapeDecoration(color: c, shape: context.style.shapeOf(context.corners(16))),
                  ),
                  SizedBox(width: context.metrics.rowGap),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(w, 11),
                      SizedBox(height: context.space(8)),
                      bar(w * .7, 9),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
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
      padding: context.insets(const EdgeInsets.only(top: 14)),
      child: Column(
        children: [
          for (final slots in failed)
            Builder(
              builder: (context) {
                final s = slots.first;
                final net = networkName(s.source.platform);
                final until = slots.map((x) => x.waitUntil).reduce((a, b) => a > b ? a : b);
                final why = until > now
                    ? inlineText(
                        context,
                        '$net asked to wait until ${foundWhen(context, until)}.',
                        '$net خواسته تا ${foundWhen(context, until)} صبر کنید.',
                      )
                    : (s.error.trim().isEmpty
                          ? inlineText(context, '$net did not answer.', '$net پاسخ نداد.')
                          : '$net: ${s.error}');
                return Padding(
                  padding: context.insets(const EdgeInsets.symmetric(vertical: 2, horizontal: 4)),
                  child: Row(
                    children: [
                      PlatformBadge(platform: s.source.platform, size: 22),
                      SizedBox(width: context.space(10)),
                      Expanded(child: Text(why, style: AppRow.subtitleStyle(context))),
                      if (until <= now)
                        TextButton(
                          onPressed: () => onRetry(slots),
                          child: Text(inlineText(context, 'Try again', 'دوباره')),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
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
      line = inlineText(
        context,
        '$net does this search for its Premium accounts only. A #hashtag works for everyone.',
        '$net این جستجو را فقط برای حساب‌های پریمیوم انجام می‌دهد. #هشتگ برای همه کار می‌کند.',
      );
    } else if (out) {
      final when = foundWhen(context, q.resetAt);
      line = inlineText(
        context,
        'Today’s free searches are used up.${when.isEmpty ? '' : ' More at $when.'} A #hashtag is always free.',
        'جستجوهای رایگان امروز تمام شد.${when.isEmpty ? '' : ' از $when دوباره.'} #هشتگ همیشه رایگان است.',
      );
    } else {
      line = inlineText(
        context,
        '${countOf(context, q.left)} of ${countOf(context, q.total)} free searches left today',
        '${countOf(context, q.left)} از ${countOf(context, q.total)} جستجوی رایگان امروز مانده',
      );
    }
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 8)),
      child: ListCard(
        children: [
          AppRow(
            leading: PlatformBadge(platform: slot.source.platform, size: context.metrics.avatar),
            title: inlineText(context, 'All public channels', 'همه‌ی کانال‌های عمومی'),
            subtitle: Text(line, style: AppRow.subtitleStyle(context)),
            end: q.premium || (out && q.stars <= 0)
                ? null
                : RowButton(
                    key: const ValueKey('find-spend'),
                    label: out ? '★ ${countOf(context, q.stars)}' : inlineText(context, 'Search', 'جستجو'),
                    onPressed: () async {
                      if (!out) return onSpend(0);
                      if (await confirmStars(context, slot)) onSpend(q.stars);
                    },
                  ),
          ),
        ],
      ),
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
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: (box.maxWidth / 130).floor().clamp(3, 6),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: hits.length,
      itemBuilder: (context, i) => _tile(context, hits[i]),
    ),
  );

  Widget _tile(BuildContext context, FoundAt f) {
    final scheme = Theme.of(context).colorScheme;
    final m = f.hit.message!;
    final media = m.media;
    final still = media != null && media.mime.startsWith('image/');
    final url = still ? search.repo.api.mediaUrl(media.url) : null;
    return Semantics(
      button: true,
      label: '${f.hit.where} ${m.body}'.trim(),
      child: CornerClip(
        corners: context.corners(12),
        child: Material(
          color: scheme.surfaceContainerHighest,
          child: InkWell(
            onTap: () => onOpen(f),
            child: Stack(
              fit: StackFit.expand,
              children: [
                SensitiveCover(
                  compact: true,
                  covered: f.hit.sensitive,
                  child: url != null
                      ? FoundPicture(url: url)
                      : Center(
                          child: Icon(
                            search.media == 'photo' ? AppIcons.image : AppIcons.circlePlay,
                            size: context.iconSize(34),
                            color: scheme.primary,
                          ),
                        ),
                ),
                PositionedDirectional(start: 4, bottom: 4, child: NetworkMark(network: f.source.platform, size: 16)),
                if ((media?.durationMs ?? 0) > 0)
                  PositionedDirectional(
                    end: 5,
                    bottom: 5,
                    child: _OnPicture(localDigits(context, durationLabel(media!.durationMs))),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
