import '../l10n/l10n.dart';

/// "1.4 MB".
String formatBytes(num bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var n = bytes, unit = 0;
  while (n >= 1024 && unit < units.length - 1) {
    n /= 1024;
    unit++;
  }
  return '${n.toStringAsFixed(unit < 2 ? 0 : 1)} ${units[unit]}';
}

/// [formatBytes] in the digits of the app's language; '' when the size is not
/// known.
String sizeLabel(int bytes) => bytes <= 0 ? '' : appDigits(formatBytes(bytes));
