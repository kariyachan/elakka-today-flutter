import 'package:elakka_today/data/models.dart';
import 'package:elakka_today/logic/alerts.dart';
import 'package:elakka_today/logic/analytics.dart';
import 'package:elakka_today/logic/calculator.dart';
import 'package:elakka_today/logic/format.dart';
import 'package:elakka_today/logic/share.dart';
import 'package:flutter_test/flutter_test.dart';

AuctionRecord rec(String id, String date, String who, {double? sold, double? avg, double? min, double? max, String status = 'ok'}) =>
    AuctionRecord(id: id, date: date, auctioneer: who, sold: sold, avg: avg, min: min, max: max, arrived: sold, status: status);

void main() {
  group('format', () {
    test('Indian digit grouping and prices', () {
      expect(groupIndian('1234567'), '12,34,567');
      expect(formatNumber(143713.0), '1,43,713');
      expect(formatPrice(2874.2634), '₹2,874.26');
      expect(formatPrice(168200, decimals: false), '₹1,68,200');
      expect(formatPrice(null), 'Unavailable');
      expect(formatKg(86731.8), '86,731.8 kg');
      expect(formatKg(49731), '49,731 kg');
    });

    test('dates and IST times', () {
      expect(formatDate('2026-11-30'), '30-11-2026');
      expect(formatWeekday('2026-11-30'), 'Monday');
      expect(formatTimeIst('2026-11-30T14:28:00.000Z'), '07:58 pm IST');
      expect(formatTimeOnDay('2026-11-30T09:15:00.000Z', '2026-11-30'), '02:45 pm IST');
      expect(formatTimeOnDay('2026-12-01T09:15:00.000Z', '2026-11-30'), '01-12-2026 02:45 pm IST');
      expect(todayIst(DateTime.utc(2026, 11, 30, 19, 0)), '2026-12-01'); // 00:30 IST next day
    });
  });

  group('analytics', () {
    // 30-11-2026 had two auctions; figures from the Spices Board page.
    final records = [
      rec('5970', '2026-11-30', 'Spice More Trading Company, Kumily', sold: 86731.8, avg: 2872.81, min: 2252, max: 3331),
      rec('5969', '2026-11-30', 'IDUKKI Dist.TRADITIONAL CARDAMOM PRODUCER COMPANY Ltd', sold: 49731, avg: 2876.8, min: 2487, max: 3364),
      rec('5968', '2026-11-28', 'Earlier', sold: 1000, avg: 2873.45, min: 2400, max: 3300),
      rec('bad', '2026-11-30', 'Invalid', sold: 99999, avg: 9999, status: 'invalid'),
    ];
    final valid = records.where((r) => r.isValid).toList();

    test('day average is weighted by quantity sold, invalid rows excluded', () {
      final days = aggregateByDay(valid);
      final cmp = latestComparison(days)!;
      expect(cmp.latest.key, '2026-11-30');
      expect(cmp.latest.avg, closeTo((86731.8 * 2872.81 + 49731 * 2876.8) / (86731.8 + 49731), 1e-9));
      expect(cmp.latest.min, 2252);
      expect(cmp.latest.max, 3364);
      expect(cmp.previous?.key, '2026-11-28');
      expect(cmp.change, closeTo(cmp.latest.avg! - 2873.45, 1e-9));
    });

    test('week summary covers the 7 days to the latest auction', () {
      final days = aggregateByDay(valid);
      final week = weekSummary(valid, days)!;
      expect(week.from, '2026-11-24');
      expect(week.to, '2026-11-30');
      expect(week.thisWeekDays, 2);
      expect(week.weekDays.length, 2);
    });

    test('decodes the compact data file', () {
      final data = decodeAuctions({
        'fetchedAt': '2026-11-30T09:08:01Z',
        'lastChangedAt': '2026-11-30T09:08:01Z',
        'auctioneers': ['A', 'B'],
        'seenAt': {'2': '2026-11-30T09:15:00Z'},
        'rows': [
          ['1', '2026-11-30', 0, 209, 51328.2, 49731, 3364, 2487, 2876.8, 'ok'],
          ['2', '2026-11-30', 1, 230, 88671, 86731.8, 3331, 2252, 2872.81, 'cleaned', ['note']],
          ['3', '2026-11-29', 1, 1, 1, 1, 1, 1, null, 'invalid'],
        ],
      });
      expect(data.all.length, 3);
      expect(data.valid.length, 2);
      expect(data.valid[1].auctioneer, 'B');
      expect(data.valid[1].seenAt, '2026-11-30T09:15:00Z');
      expect(data.valid[0].seenAt, isNull);
    });
  });

  group('sync log', () {
    SyncLogEntry entry(String at) => SyncLogEntry(at: at, success: true);

    test('keeps only entries from today in IST, in order', () {
      final log = [
        entry('2026-12-11T15:30:00.000Z'), // 21:00 IST, 11-12
        entry('2026-12-10T18:31:00.000Z'), // 00:01 IST, 11-12
        entry('2026-12-10T18:29:00.000Z'), // 23:59 IST, 10-12
        entry('2026-12-09T15:30:00.000Z'),
        entry(''),
      ];
      final today = syncLogForToday(log, now: DateTime.utc(2026, 12, 11, 6));
      expect(today.map((e) => e.at), ['2026-12-11T15:30:00.000Z', '2026-12-10T18:31:00.000Z']);
    });

    test('is empty when nothing ran today', () {
      expect(syncLogForToday([entry('2026-12-09T15:30:00.000Z')], now: DateTime.utc(2026, 12, 11, 6)), isEmpty);
    });
  });

  group('calculator', () {
    test('parses user amounts', () {
      expect(parseAmount('1,250.5'), 1250.5);
      expect(parseAmount(' 50 '), 50);
      expect(parseAmount('abc'), isNull);
    });

    test('estimates and values at the day’s prices', () {
      final e = estimateValue(50, 2874.26, 10).estimate!;
      expect(e.gross, 143713);
      expect(e.charges, 14371.3);
      expect(e.net, 129341.7);
      expect(estimateValue(0, 2874).error, EstimateError.quantity);
      final v = valuesAtRates(50, low: 2252, avg: 2874.26, high: 3364);
      expect(v.low, 112600);
      expect(v.high, 168200);
    });
  });

  group('alerts', () {
    test('compares in whole rupees and keys each day', () {
      final hit = alertHit(const PriceAlert(above: 2877), date: '2026-11-30', avg: 2876.8)!;
      expect(hit.above, isTrue);
      expect(hit.key, '2026-11-30|above|2877');
      expect(alertHit(const PriceAlert(above: 2878), date: '2026-11-30', avg: 2876.8), isNull);
      expect(alertHit(const PriceAlert(below: 2900), date: '2026-11-30', avg: 2876.8)?.above, isFalse);
    });

    test('form validation', () {
      expect(parseAlertForm('3,000', '').alert?.above, 3000);
      expect(parseAlertForm('', '').error, AlertFormError.empty);
      expect(parseAlertForm('abc', '').error, AlertFormError.above);
      expect(parseAlertForm('', '0').error, AlertFormError.below);
      expect(parseAlertForm('2500', '2500').error, AlertFormError.order);
    });

    test('stored alerts are validated', () {
      expect(PriceAlert.fromJson({'above': 3000, 'below': 2500})?.below, 2500);
      expect(PriceAlert.fromJson({'above': 2500, 'below': 3000}), isNull);
      expect(PriceAlert.fromJson('x'), isNull);
    });

    test('notification text', () {
      final hit = alertHit(const PriceAlert(above: 2800), date: '2026-11-30', avg: 2876.8)!;
      expect(fillAlertText('{price} ≥ {target} on {date}', hit), '₹2,877 ≥ ₹2,800 on 30-11-2026');
    });
  });

  test('share summary', () {
    final valid = [
      rec('1', '2026-11-30', 'A', sold: 100, avg: 2900, min: 2500, max: 3300),
      rec('2', '2026-11-28', 'A', sold: 100, avg: 2800, min: 2400, max: 3200),
    ];
    final cmp = latestComparison(aggregateByDay(valid))!;
    final text = buildPriceSummary(cmp, [valid.first], url: 'https://example.org/');
    expect(text, contains('30-11-2026'));
    expect(text, contains('₹2,900.00'));
    expect(text, contains('▲'));
    expect(text, endsWith('https://example.org/'));
    expect(whatsAppLink('a b').toString(), 'https://wa.me/?text=a%20b');
  });
}
