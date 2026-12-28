import 'package:buddy/src/core/l10n/more_fa.dart';
import 'package:buddy/src/features/messengers/presentation/login/login_tutorials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('network-specific, generic and none', () {
    expect(
      tutorialFor('telegram', 'Telegram', 'fi.mau.telegram.login.qr', 'display_and_wait')!.steps.join(),
      contains('Link Desktop Device'),
    );
    final c = tutorialFor('linkedin', 'LinkedIn', 'fi.mau.linkedin.login.cookies', 'cookies')!;
    expect(c.title, 'Sign in to LinkedIn');
    expect(
      tutorialFor('gvoice', 'Google Voice', 'fi.mau.gvoice.login.cookies', 'cookies')!.title,
      'Sign in to Google Voice',
    );
    expect(tutorialFor('telegram', 'Telegram', 'x.complete', 'complete'), isNull);
  });

  test('the Iranian networks have a guide for their steps, in Persian too', () {
    for (final (id, step) in [
      ('bale', 'login'), ('igap', 'phone'), ('rubika', 'phone'), ('rubika', 'bot'), ('soroush', 'login'), //
      ('eitaa', 'phone'),
      ('basalam', 'login'),
      ('goftino', 'login'),
      ('gap', 'login'),
      ('gap', 'address'),
      ('divar', 'code'), //
      ('bale', 'phone'), ('bale', 'code'), ('bale', 'password'), //
      ('soroush', 'phone'), ('soroush', 'code'), ('soroush', 'password'), //
    ]) {
      final t = tutorialFor(id, id, 'fi.mau.$id.$step', 'user_input');
      expect(t, isNotNull, reason: '$id $step');
      for (final text in [t!.title, ...t.steps, ?t.note]) {
        expect(moreFa, contains(text), reason: '$id $step');
      }
    }
  });
}
