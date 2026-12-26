import '../../../core/l10n/l10n.dart';

String short(String s, int n) => s.length <= n ? s : s.substring(0, n);

String fmtDuration(int sec) =>
    appDigits(_fmtDurationText(sec));

String _fmtDurationText(int sec) {
  if (sec < 60) return '${sec}s';
  if (sec < 3600) return '${(sec / 60).floor()}m';
  if (sec < 86400) return '${(sec / 3600).floor()}h';
  return '${(sec / 86400).floor()}d';
}
