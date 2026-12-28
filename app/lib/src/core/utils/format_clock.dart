/// The length of a clip as a clock: 3:07, 1:02:45 (digits of English; `appDigits` makes them the language's).
String clockOf(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  final minutes = m.toString().padLeft(h > 0 ? 2 : 1, '0');
  final seconds = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$minutes:$seconds' : '$minutes:$seconds';
}
