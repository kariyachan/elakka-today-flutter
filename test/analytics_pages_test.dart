import 'package:elakka_today/data/models.dart';
import 'package:elakka_today/logic/analytics.dart';
import 'package:flutter_test/flutter_test.dart';

AuctionRecord rec(String id, String date, String who, {double? sold, double? avg}) =>
    AuctionRecord(id: id, date: date, auctioneer: who, sold: sold, avg: avg, min: avg == null ? null : avg - 100, max: avg == null ? null : avg + 100);

void main() {
  test('period keys follow the website', () {
    expect(periodKey('2026-12-01', Period.day), '2026-12-01');
    expect(periodKey('2026-12-01', Period.week), '2026-11-30'); // Monday
    expect(periodKey('2026-12-06', Period.week), '2026-11-30'); // Sunday belongs to the same week
    expect(periodKey('2026-12-01', Period.month), '2026-12');
    expect(periodKey('2026-12-01', Period.quarter), '2026-Q4');
    expect(periodKey('2026-02-01', Period.quarter), '2026-Q1');
    expect(periodKey('2026-12-01', Period.year), '2026');
  });

  test('monthly aggregates are weighted and ordered oldest first', () {
    final rows = [
      rec('3', '2026-12-01', 'A', sold: 100, avg: 3000),
      rec('2', '2026-11-30', 'A', sold: 100, avg: 2800),
      rec('1', '2026-11-02', 'B', sold: 300, avg: 2600),
    ];
    final months = aggregateByPeriod(rows, Period.month);
    expect(months.map((m) => m.key), ['2026-11', '2026-12']);
    expect(months.first.avg, (100 * 2800 + 300 * 2600) / 400);
    expect(months.first.start, '2026-11-02');
    expect(months.first.end, '2026-11-30');
    expect(months.first.label, 'Nov 2026');
  });

  test('previous session average is per auctioneer, skipping missing averages', () {
    final rows = [
      rec('1', '2026-11-28', 'A', sold: 1, avg: 2800),
      rec('2', '2026-11-29', 'A', sold: 1, avg: null),
      rec('3', '2026-11-30', 'A', sold: 1, avg: 2900),
      rec('4', '2026-11-30', 'B', sold: 1, avg: 2700),
    ];
    final prev = previousSessionAvg(rows);
    expect(prev['1'], isNull);
    expect(prev['3'], 2800);
    expect(prev['4'], isNull);
  });

  test('auctioneer summaries and filters', () {
    final rows = [
      rec('1', '2026-11-28', 'A', sold: 100, avg: 2800),
      rec('2', '2026-11-30', 'A', sold: 300, avg: 3000),
      rec('3', '2026-11-30', 'B', sold: 100, avg: 2700),
    ];
    final s = auctioneerSummaries(rows);
    expect(s.first.auctioneer, 'A');
    expect(s.first.lastDate, '2026-11-30');
    expect(s.first.avg, 2950);
    expect(filterRecords(rows, from: '2026-11-29'), hasLength(2));
    expect(filterRecords(rows, auctioneer: 'B'), hasLength(1));
  });

  test('year-over-year months and data health', () {
    final byYear = monthlyByYear([rec('1', '2026-12-01', 'A', sold: 1, avg: 3000), rec('2', '2025-12-02', 'A', sold: 1, avg: 2000)]);
    expect(byYear[2026]![11], 3000);
    expect(byYear[2026]![0], isNull);
    expect(byYear[2025]![11], 2000);

    final now = DateTime.utc(2026, 12, 2, 12);
    expect(healthOf(null, now), Health.unknown);
    expect(healthOf(const SyncStatus(result: 'failed', checkedAt: '2026-12-02T11:00:00Z'), now), Health.failed);
    expect(healthOf(const SyncStatus(result: 'unchanged', checkedAt: '2026-12-02T11:00:00Z'), now), Health.ok);
    expect(healthOf(const SyncStatus(result: 'unchanged', checkedAt: '2026-11-30T11:00:00Z'), now), Health.stale);
  });
}
