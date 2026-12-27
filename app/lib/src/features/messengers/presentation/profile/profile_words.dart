import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../domain/models/messenger_group.dart';

export '../../../../design/widgets/profile_parts.dart';

/// What a profile says about whether someone is around, in words, or '' when the network did not say.
String presenceText(BuildContext context, BridgedPresence? p, {DateTime? now}) {
  if (p == null || !p.known) return '';
  if (p.online) return inlineText(context, 'online', 'آنلاین');
  final seen = p.lastSeen;
  if (seen != null) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(seen.year, seen.month, seen.day);
    final locale = Localizations.localeOf(context).toString();
    final time = DateFormat.Hm(locale).format(seen);
    final String when;
    if (day == today) {
      when = inlineText(context, 'today at $time', 'امروز $time');
    } else if (day == today.subtract(const Duration(days: 1))) {
      when = inlineText(context, 'yesterday at $time', 'دیروز $time');
    } else {
      when = DateFormat.yMMMd(locale).format(seen);
    }
    return inlineText(context, 'last seen $when', 'آخرین بازدید $when');
  }
  return switch (p.approx) {
    'recently' => inlineText(context, 'last seen recently', 'آخرین بازدید: به‌تازگی'),
    'last_week' => inlineText(context, 'last seen within a week', 'آخرین بازدید: در هفته‌ی گذشته'),
    'last_month' => inlineText(context, 'last seen within a month', 'آخرین بازدید: در ماه گذشته'),
    _ => '',
  };
}

/// A span of seconds as the words a person says it in ("30 seconds", "1 hour", "7 days").
String spanText(BuildContext context, int seconds) {
  String n(int v, String one, String many, String fa) => inlineText(context, '$v ${v == 1 ? one : many}', '$v $fa');
  if (seconds % 86400 == 0) return n(seconds ~/ 86400, 'day', 'days', 'روز');
  if (seconds % 3600 == 0) return n(seconds ~/ 3600, 'hour', 'hours', 'ساعت');
  if (seconds % 60 == 0) return n(seconds ~/ 60, 'minute', 'minutes', 'دقیقه');
  return n(seconds, 'second', 'seconds', 'ثانیه');
}

String warningText(BuildContext context, String w) => switch (w) {
  'scam' => inlineText(context, 'Scam', 'کلاهبرداری'),
  'fake' => inlineText(context, 'Fake account', 'حساب جعلی'),
  'restricted' => inlineText(context, 'Restricted', 'محدود‌شده'),
  'deleted' => inlineText(context, 'Deleted account', 'حساب حذف‌شده'),
  'deactivated' => inlineText(context, 'Deactivated account', 'حساب غیرفعال'),
  'archived' => inlineText(context, 'Archived', 'بایگانی‌شده'),
  _ => w,
};

/// The info rows every profile shares: about, handle, phone, email, birthday, links, extra fields and the counts.
/// Rows for what the network did not say are not drawn.
List<Widget> profileInfoRows(BuildContext context, BridgedProfile p, {required void Function(String url) openUrl}) {
  String t(String en, String fa) => inlineText(context, en, fa);
  final person = p.isPerson;
  final rows = <Widget>[
    if (p.about.isNotEmpty)
      ProfileRow(
        key: const ValueKey('profile-about'),
        label: person ? t('Bio', 'درباره') : t('Description', 'توضیحات'),
        value: p.about,
        icon: AppIcons.info,
      ),
    if (p.username.isNotEmpty)
      ProfileRow(
        key: const ValueKey('profile-username'),
        label: t('Username', 'نام کاربری'),
        value: '\u200E@${p.username}',
        icon: AppIcons.at,
      ),
    if (p.phone.isNotEmpty)
      ProfileRow(key: const ValueKey('profile-phone'), label: t('Phone', 'تلفن'), value: p.phone, icon: AppIcons.phone),
    if (p.email.isNotEmpty)
      ProfileRow(key: const ValueKey('profile-email'), label: t('Email', 'ایمیل'), value: p.email, icon: AppIcons.mail),
    if (p.birthday.isNotEmpty)
      ProfileRow(
        key: const ValueKey('profile-birthday'),
        label: t('Birthday', 'تولد'),
        value: p.birthday,
        icon: AppIcons.cake,
      ),
    if (p.inviteLink.isNotEmpty)
      ProfileRow(
        key: const ValueKey('profile-invite'),
        label: p.isChannel ? t('Channel link', 'پیوند کانال') : t('Invite link', 'پیوند دعوت'),
        value: p.inviteLink,
        icon: AppIcons.link,
        maxLines: 2,
      ),
    for (final l in p.links)
      if (l.url != p.inviteLink)
        ProfileRow(
          label: l.label,
          value: l.url,
          icon: AppIcons.externalLink,
          copy: false,
          maxLines: 2,
          onTap: () => openUrl(l.url),
        ),
    for (final f in p.fields)
      ProfileRow(key: ValueKey('profile-field-${f.key}'), label: f.label, value: f.value, icon: _fieldIcon(f.key)),
    if (p.created != null)
      ProfileRow(
        label: person ? t('Joined', 'عضو شده') : t('Created', 'ساخته شده'),
        value: DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(p.created!),
        icon: AppIcons.calendar,
        copy: false,
      ),
    if (p.linkedChat.isNotEmpty)
      ProfileRow(
        label: p.isChannel ? t('Discussion group', 'گروه گفتگو') : t('Channel', 'کانال'),
        value: p.linkedChat,
        icon: AppIcons.messagesSquare,
        copy: false,
      ),
    if (p.slowmodeSeconds > 0)
      ProfileRow(
        label: t('Slow mode', 'حالت آهسته'),
        value: spanText(context, p.slowmodeSeconds),
        icon: AppIcons.hourglass,
        copy: false,
      ),
    if (p.disappearingSeconds > 0)
      ProfileRow(
        label: t('Disappearing messages', 'پیام‌های ناپدیدشونده'),
        value: spanText(context, p.disappearingSeconds),
        icon: AppIcons.timer,
        copy: false,
      ),
    if (p.commonChats > 0)
      ProfileRow(
        label: t('Groups in common', 'گروه‌های مشترک'),
        value: '${p.commonChats}',
        icon: AppIcons.people,
        copy: false,
      ),
  ];
  return rows;
}

IconData _fieldIcon(String key) => switch (key) {
  'title' || 'role' => AppIcons.idCard,
  'pronouns' => AppIcons.person,
  'timezone' => AppIcons.clock,
  'status' => AppIcons.smile,
  'address' => AppIcons.mapPin,
  'category' || 'business_name' => AppIcons.store,
  'premium' || 'nitro' => AppIcons.award,
  'owner' || 'created_by' => AppIcons.userRoundCog,
  _ => AppIcons.tag,
};
