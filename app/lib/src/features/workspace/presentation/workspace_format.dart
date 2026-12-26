import '../../../core/l10n/l10n.dart';

String timeAgo(DateTime t) =>
    appDigits(_timeAgoText(t));

String _timeAgoText(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return '${t.day}/${t.month}';
}

String short(String s, int n) => s.length <= n ? s : s.substring(0, n);

String fmtDuration(int sec) =>
    appDigits(_fmtDurationText(sec));

String _fmtDurationText(int sec) {
  if (sec < 60) return '${sec}s';
  if (sec < 3600) return '${(sec / 60).floor()}m';
  if (sec < 86400) return '${(sec / 3600).floor()}h';
  return '${(sec / 86400).floor()}d';
}
