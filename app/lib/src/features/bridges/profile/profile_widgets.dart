import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/models/messenger.dart';
import '../../explore/explore_text.dart';

/// What a profile says about whether someone is around, in words, or '' when the network did not say.
String presenceText(BuildContext context, BridgedPresence? p, {DateTime? now}) {
  if (p == null || !p.known) return '';
  if (p.online) return exploreText(context, 'online', 'آنلاین');
  final seen = p.lastSeen;
  if (seen != null) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(seen.year, seen.month, seen.day);
    final locale = Localizations.localeOf(context).toString();
    final time = DateFormat.Hm(locale).format(seen);
    final String when;
    if (day == today) {
      when = exploreText(context, 'today at $time', 'امروز $time');
    } else if (day == today.subtract(const Duration(days: 1))) {
      when = exploreText(context, 'yesterday at $time', 'دیروز $time');
    } else {
      when = DateFormat.yMMMd(locale).format(seen);
    }
    return exploreText(context, 'last seen $when', 'آخرین بازدید $when');
  }
  return switch (p.approx) {
    'recently' => exploreText(context, 'last seen recently', 'آخرین بازدید: به‌تازگی'),
    'last_week' => exploreText(context, 'last seen within a week', 'آخرین بازدید: در هفتهٔ گذشته'),
    'last_month' => exploreText(context, 'last seen within a month', 'آخرین بازدید: در ماه گذشته'),
    _ => '',
  };
}

/// A span of seconds as the words a person says it in ("30 seconds", "1 hour", "7 days").
String spanText(BuildContext context, int seconds) {
  String n(int v, String one, String many, String fa) => exploreText(context, '$v ${v == 1 ? one : many}', '$v $fa');
  if (seconds % 86400 == 0) return n(seconds ~/ 86400, 'day', 'days', 'روز');
  if (seconds % 3600 == 0) return n(seconds ~/ 3600, 'hour', 'hours', 'ساعت');
  if (seconds % 60 == 0) return n(seconds ~/ 60, 'minute', 'minutes', 'دقیقه');
  return n(seconds, 'second', 'seconds', 'ثانیه');
}

String warningText(BuildContext context, String w) => switch (w) {
      'scam' => exploreText(context, 'Scam', 'کلاهبرداری'),
      'fake' => exploreText(context, 'Fake account', 'حساب جعلی'),
      'restricted' => exploreText(context, 'Restricted', 'محدود‌شده'),
      'deleted' => exploreText(context, 'Deleted account', 'حساب حذف‌شده'),
      'deactivated' => exploreText(context, 'Deactivated account', 'حساب غیرفعال'),
      'archived' => exploreText(context, 'Archived', 'بایگانی‌شده'),
      _ => w,
    };

/// The top of a profile, as Telegram draws it: a large picture, the name with a badge, one status line.
class ProfileHero extends StatelessWidget {
  const ProfileHero({super.key, required this.avatar, required this.name, this.status = '', this.verified = false, this.bot = false, this.warning = '', this.online = false, this.nameKey = const ValueKey('profile-name')});
  final Widget avatar;
  final String name;
  final String status;
  final bool verified;
  final bool bot;
  final String warning;

  /// The status line is drawn in the accent colour (someone online now).
  final bool online;
  final Key nameKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
      child: Column(children: [
        avatar,
        const SizedBox(height: AppSpacing.md),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(name, key: nameKey, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
          if (verified) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.verified_rounded, key: const ValueKey('profile-verified'), size: 20, color: scheme.primary)),
          if (bot) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.smart_toy_outlined, key: const ValueKey('profile-bot'), size: 20, color: scheme.onSurfaceVariant)),
        ]),
        if (status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(status, key: const ValueKey('profile-status'), textAlign: TextAlign.center, style: TextStyle(color: online ? scheme.primary : scheme.onSurfaceVariant, fontSize: 14.5)),
          ),
        if (warning.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Container(
              key: const ValueKey('profile-warning'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(999)),
              child: Text(warningText(context, warning), style: TextStyle(color: scheme.onErrorContainer, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    );
  }
}

/// One round action under the name: Message, Mute, Add people.
class ProfileAction extends StatelessWidget {
  const ProfileAction({super.key, required this.icon, required this.label, required this.onTap, this.destructive = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.primary;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Opacity(
                opacity: onTap == null ? .45 : 1,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, color: color, size: 24),
                  const SizedBox(height: 4),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded block of rows, as Telegram groups a profile's info.
class ProfileSection extends StatelessWidget {
  const ProfileSection({super.key, this.title = '', required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, 0, 6), child: Text(title, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 13.5))),
        Material(color: scheme.surfaceContainerLow, borderRadius: BorderRadius.circular(18), clipBehavior: Clip.antiAlias, child: Column(children: children)),
      ]),
    );
  }
}

/// One line of a profile: the value large, its label small under it; tapping copies the value.
class ProfileRow extends StatelessWidget {
  const ProfileRow({super.key, required this.label, required this.value, this.icon, this.copy = true, this.onTap, this.maxLines = 6});
  final String label;
  final String value;
  final IconData? icon;
  final bool copy;
  final VoidCallback? onTap;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap ??
          (copy
              ? () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(exploreText(context, 'Copied', 'کپی شد')), duration: const Duration(seconds: 1)));
                }
              : null),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) Padding(padding: const EdgeInsetsDirectional.only(end: AppSpacing.md, top: 2), child: Icon(icon, size: 22, color: scheme.onSurfaceVariant)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 1),
              Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The info rows every profile shares: about, handle, phone, email, birthday, links, extra fields and the counts.
/// Rows for what the network did not say are not drawn.
List<Widget> profileInfoRows(BuildContext context, BridgedProfile p, {required void Function(String url) openUrl}) {
  String t(String en, String fa) => exploreText(context, en, fa);
  final person = p.isPerson;
  final rows = <Widget>[
    if (p.about.isNotEmpty) ProfileRow(key: const ValueKey('profile-about'), label: person ? t('Bio', 'درباره') : t('Description', 'توضیحات'), value: p.about, icon: Icons.info_outline_rounded),
    if (p.username.isNotEmpty) ProfileRow(key: const ValueKey('profile-username'), label: t('Username', 'نام کاربری'), value: '@${p.username}', icon: Icons.alternate_email_rounded),
    if (p.phone.isNotEmpty) ProfileRow(key: const ValueKey('profile-phone'), label: t('Phone', 'تلفن'), value: p.phone, icon: Icons.phone_outlined),
    if (p.email.isNotEmpty) ProfileRow(key: const ValueKey('profile-email'), label: t('Email', 'ایمیل'), value: p.email, icon: Icons.mail_outline_rounded),
    if (p.birthday.isNotEmpty) ProfileRow(key: const ValueKey('profile-birthday'), label: t('Birthday', 'تولد'), value: p.birthday, icon: Icons.cake_outlined),
    if (p.inviteLink.isNotEmpty) ProfileRow(key: const ValueKey('profile-invite'), label: p.isChannel ? t('Channel link', 'پیوند کانال') : t('Invite link', 'پیوند دعوت'), value: p.inviteLink, icon: Icons.link_rounded, maxLines: 2),
    for (final l in p.links)
      if (l.url != p.inviteLink) ProfileRow(label: l.label, value: l.url, icon: Icons.open_in_new_rounded, copy: false, maxLines: 2, onTap: () => openUrl(l.url)),
    for (final f in p.fields) ProfileRow(key: ValueKey('profile-field-${f.key}'), label: f.label, value: f.value, icon: _fieldIcon(f.key)),
    if (p.created != null) ProfileRow(label: person ? t('Joined', 'عضو شده') : t('Created', 'ساخته شده'), value: DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(p.created!), icon: Icons.event_outlined, copy: false),
    if (p.linkedChat.isNotEmpty) ProfileRow(label: p.isChannel ? t('Discussion group', 'گروه گفتگو') : t('Channel', 'کانال'), value: p.linkedChat, icon: Icons.forum_outlined, copy: false),
    if (p.slowmodeSeconds > 0) ProfileRow(label: t('Slow mode', 'حالت آهسته'), value: spanText(context, p.slowmodeSeconds), icon: Icons.hourglass_bottom_rounded, copy: false),
    if (p.disappearingSeconds > 0) ProfileRow(label: t('Disappearing messages', 'پیام‌های ناپدیدشونده'), value: spanText(context, p.disappearingSeconds), icon: Icons.timer_outlined, copy: false),
    if (p.commonChats > 0) ProfileRow(label: t('Groups in common', 'گروه‌های مشترک'), value: '${p.commonChats}', icon: Icons.group_outlined, copy: false),
  ];
  return rows;
}

IconData _fieldIcon(String key) => switch (key) {
      'title' || 'role' => Icons.badge_outlined,
      'pronouns' => Icons.person_outline_rounded,
      'timezone' => Icons.schedule_rounded,
      'status' => Icons.mood_rounded,
      'address' => Icons.place_outlined,
      'category' || 'business_name' => Icons.storefront_outlined,
      'premium' || 'nitro' => Icons.workspace_premium_outlined,
      'owner' || 'created_by' => Icons.manage_accounts_outlined,
      _ => Icons.label_outline_rounded,
    };
