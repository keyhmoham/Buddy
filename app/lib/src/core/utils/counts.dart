import '../l10n/l10n.dart';

/// [n] as a short count: 1.2K for 1200.
String compactCount(int n) =>
    appDigits(_compactCountText(n));

String _compactCountText(int n) {
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}
