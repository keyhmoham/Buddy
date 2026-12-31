import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/shared/links/legal_links.dart';

void main() {
  test('outside the web the legal pages are read on the public site, in the language of the app', () {
    expect('${legalPage('privacy', 'fa')}', 'https://tooti.site/privacy');
    expect('${legalPage('terms', 'en')}', 'https://tooti.site/terms?lang=en');
  });
}
