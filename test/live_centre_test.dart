import 'package:elakka_today/config.dart';
import 'package:elakka_today/data/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The live player opens on the centre picked last time, kept in the app's settings.

void main() {
  test('remembers the live centre picked last, ignoring unknown values', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    expect(settings.liveCentre, isNull);

    settings.liveCentre = 'puttady';
    expect(settings.liveCentre, 'puttady');
    expect(Settings(settings.prefs).liveCentre, 'puttady'); // read back, as on the next launch

    settings.liveCentre = 'somewhere-else'; // not a centre the page knows: cleared
    expect(settings.liveCentre, isNull);

    SharedPreferences.setMockInitialValues({SettingsKeys.liveCentre: 'x"><script>'});
    expect(Settings(await SharedPreferences.getInstance()).liveCentre, isNull);
  });

  test('Puttady is the default centre', () {
    expect(AppConfig.defaultLiveCentre, 'puttady');
    expect(AppConfig.liveCentres, contains(AppConfig.defaultLiveCentre));
  });

  test('player link carries the saved centre', () {
    expect(AppConfig.livePlayer(lang: 'ml', dark: true, centre: 'puttady').query, 'lang=ml&theme=dark&centre=puttady');
    expect(AppConfig.livePlayer(lang: 'en', dark: false).query, 'lang=en&theme=light');
  });
}
