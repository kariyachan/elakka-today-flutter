import 'package:elakka_today/data/settings.dart';
import 'package:elakka_today/i18n/i18n.dart';
import 'package:elakka_today/logic/analytics.dart';
import 'package:elakka_today/logic/price_change.dart';
import 'package:elakka_today/services/price_change_alerts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Price-change notifications: one per newly published result, facts only.

Day _day(String date, double? avg, {int sessions = 1}) =>
    Day(date, Totals(sessions: sessions, lots: 100, arrived: 10000, sold: 9900, avg: avg));

LatestComparison _cmp(Day latest, [Day? previous]) =>
    LatestComparison(latest: latest, previous: previous, change: null, changePct: null);

void main() {
  setUp(() => I18n.lang = Lang.en);

  group('PriceChange', () {
    test('rounds to the rupee and works out the move from the day before', () {
      final p = priceChangeOf(_cmp(_day('2026-12-04', 2825.37, sessions: 1), _day('2026-12-03', 2768.4)))!;
      expect(p.avg, 2825);
      expect(p.change, 57);
      expect(p.changePct, closeTo(2.06, 0.01));
      expect(p.key, '2026-12-04|1');
    });

    test('a new day or another auction on the same day is newer; corrections and older data are not', () {
      final p = priceChangeOf(_cmp(_day('2026-12-04', 2825, sessions: 2)))!;
      expect(p.isNewerThan(null), isTrue);
      expect(p.isNewerThan('2026-12-03|2'), isTrue);
      expect(p.isNewerThan('2026-12-04|1'), isTrue);
      expect(p.isNewerThan('2026-12-04|2'), isFalse); // same result, e.g. a corrected figure
      expect(p.isNewerThan('2026-12-05|1'), isFalse); // older data than already notified
    });

    test('no notification text without an average', () {
      expect(priceChangeOf(_cmp(_day('2026-12-04', null))), isNull);
      expect(priceChangeOf(null), isNull);
    });

    test('notification text: up, down, unchanged and first result', () {
      final up = priceChangeOf(_cmp(_day('2026-12-04', 2825), _day('2026-12-03', 2768)))!;
      expect(priceChangeTitle(up), 'Cardamom ▲ ₹57 · ₹2,825/kg');
      expect(priceChangeBody(up), '04-12-2026 auction average ₹2,825/kg, ▲ ₹57 (2.1%) from 03-12-2026. Published Spices Board results.');

      final down = priceChangeOf(_cmp(_day('2026-12-04', 2700), _day('2026-12-03', 2768)))!;
      expect(priceChangeTitle(down), 'Cardamom ▼ ₹68 · ₹2,700/kg');
      expect(priceChangeBody(down), contains('▼ ₹68 (2.5%) from 03-12-2026'));

      final same = priceChangeOf(_cmp(_day('2026-12-04', 2768), _day('2026-12-03', 2768)))!;
      expect(priceChangeTitle(same), 'Cardamom unchanged · ₹2,768/kg');
      expect(priceChangeBody(same), contains('unchanged from 03-12-2026'));

      final first = priceChangeOf(_cmp(_day('2026-12-04', 2825)))!;
      expect(priceChangeTitle(first), 'Cardamom ₹2,825/kg');
      expect(priceChangeBody(first), '04-12-2026 auction average ₹2,825/kg. Published Spices Board results.');
    });

    test('Malayalam text has no untranslated placeholders', () {
      I18n.lang = Lang.ml;
      final up = priceChangeOf(_cmp(_day('2026-12-04', 2825), _day('2026-12-03', 2768)))!;
      expect(priceChangeTitle(up), 'ഏലം ▲ ₹57 · ₹2,825/കിലോ');
      expect(priceChangeBody(up), isNot(contains('{')));
    });
  });

  group('notifyPriceChange', () {
    late Settings settings;
    late List<String> shown;
    Future<void> show(String title, String body) async => shown.add(title);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = Settings(await SharedPreferences.getInstance());
      shown = [];
    });

    test('does nothing while turned off', () async {
      expect(await notifyPriceChange(settings, _cmp(_day('2026-12-04', 2825)), show: show), isFalse);
      expect(shown, isEmpty);
    });

    test('notifies each new result once, and never for the one seen when turning on', () async {
      settings.changeAlerts = true;
      markPriceChangeSeen(settings, _cmp(_day('2026-12-04', 2825, sessions: 1)));
      expect(await notifyPriceChange(settings, _cmp(_day('2026-12-04', 2825, sessions: 1)), show: show), isFalse);

      // The day's second auction is published.
      final second = _cmp(_day('2026-12-04', 2840, sessions: 2), _day('2026-12-03', 2768));
      expect(await notifyPriceChange(settings, second, show: show), isTrue);
      expect(await notifyPriceChange(settings, second, show: show), isFalse); // the other side already did
      expect(shown, ['Cardamom ▲ ₹72 · ₹2,840/kg']);

      // Next auction day.
      expect(await notifyPriceChange(settings, _cmp(_day('2026-12-05', 2800), _day('2026-12-04', 2840)), show: show), isTrue);
      expect(shown.last, 'Cardamom ▼ ₹40 · ₹2,800/kg');
      expect(settings.changeNotified, '2026-12-05|1');

      // An old cached copy shows up again: no notification.
      expect(await notifyPriceChange(settings, second, show: show), isFalse);
      expect(shown, hasLength(2));
    });

    test('the setting and the last notified result are saved', () async {
      settings.changeAlerts = true;
      settings.changeNotified = '2026-12-04|2';
      final again = Settings(settings.prefs);
      expect(again.changeAlerts, isTrue);
      expect(again.changeNotified, '2026-12-04|2');
      settings.changeAlerts = false;
      expect(Settings(settings.prefs).changeAlerts, isFalse);
    });
  });
}
