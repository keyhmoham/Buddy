import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/features/messengers/presentation/login/phone_countries.dart';

void main() {
  final iran = defaultPhoneCountry;
  test('Iran is the default', () {
    expect(iran.iso, 'IR');
    expect(iran.dial, 98);
    expect(iran.flag, '🇮🇷');
  });
  test('joins the code and the national number', () {
    expect(composePhone(iran, '912 345 6789'), '+989123456789');
    expect(composePhone(iran, '0912-345-6789'), '+989123456789');
  });
  test('strips a code typed by the person', () {
    expect(composePhone(iran, '+98 912 345 6789'), '+989123456789');
    expect(composePhone(iran, '0098 912 345 6789'), '+989123456789');
  });
  test('a different typed code wins', () {
    expect(composePhone(iran, '+1 415 555 0100'), '+14155550100');
  });
  test('nothing typed is null', () {
    expect(composePhone(iran, '  '), isNull);
    expect(composePhone(iran, '0'), isNull);
  });
}
