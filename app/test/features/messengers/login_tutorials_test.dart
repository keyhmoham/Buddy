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
}
