import '../l10n/l10n.dart';

/// What to tell the person about [error]: the sentence in it, without the
/// names a program gives its failures.
String errorText(Object error) {
  final text = '$error'
      .replaceFirst(RegExp(r'^(?:\w*(?:Exception|Error)(?:\([^)]*\))?|Bad state|Invalid argument\(s\))\s*:\s*'), '')
      .trim();
  // A bare name is no sentence either.
  return text.isEmpty || RegExp(r'^(?:\w*(?:Exception|Error)|Instance of .*)$').hasMatch(text)
      ? appL10n.somethingWentWrong
      : text;
}
