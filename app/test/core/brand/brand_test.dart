import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tooti/src/core/brand/brand.dart';
import 'package:tooti/src/core/l10n/l10n.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Brand.reset();
    AppLocales.current = AppLocales.english;
  });
  tearDown(Brand.reset);

  test('without a setting the default name stays everywhere', () {
    expect(Brand.say('Decillion assistant'), 'Decillion assistant');
    expect(appL10n.decillionAssistant(Brand.shown), 'Decillion assistant');
    expect(appL10n.data('Decillion assistant'), 'Decillion assistant');
  });

  test('the node name replaces the default in strings, lookups and Persian', () async {
    await Brand.apply({'name': 'Acme', 'agent': 'acme', 'handle': 'acmebot'});
    expect(Brand.name, 'Acme');
    expect(Brand.handle, 'acmebot');
    expect(Brand.say('Your Decillion node'), 'Your Acme node');
    expect(Brand.say('سرور دسیلیون'), 'سرور Acme');
    expect(appL10n.data('Decillion assistant'), 'Acme assistant');
    expect(appL10n.couldNotOpenDecillionAssistant3('x', Brand.shown), contains('Acme'));
    AppLocales.current = AppLocales.persian;
    expect(appL10n.decillionAssistant(Brand.shown), contains('Acme'));
  });

  test('the default is written in Persian in Persian', () {
    AppLocales.current = AppLocales.persian;
    expect(Brand.shown, 'دسیلیون');
  });

  test('the last answer is kept for the next launch; junk is ignored', () async {
    await Brand.apply({'name': 'Acme'});
    Brand.reset();
    await Brand.restore();
    expect(Brand.name, 'Acme');
    expect(Brand.agent, 'acme');
    Brand.reset();
    await Brand.apply('nonsense');
    await Brand.apply({'name': ' '});
    expect(Brand.name, 'Decillion');
  });

  test('answers of the real node handler (DecillionAIOS dev 77fbdea) are taken as they are', () async {
    // settings.brand with DECILLION_BRAND_NAME unset, then set to "Tooti AI".
    await Brand.apply(jsonDecode('{"agent":"decillion","handle":"decillion","name":"Decillion"}'));
    expect([Brand.name, Brand.agent, Brand.handle], ['Decillion', 'decillion', 'decillion']);
    expect(Brand.say('Your Decillion node'), 'Your Decillion node');
    await Brand.apply(jsonDecode('{"agent":"tooti ai","handle":"tootiai","name":"Tooti AI"}'));
    expect([Brand.name, Brand.agent, Brand.handle], ['Tooti AI', 'tooti ai', 'tootiai']);
    expect(appL10n.data('Decillion assistant'), 'Tooti AI assistant');
  });
}
