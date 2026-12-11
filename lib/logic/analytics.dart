import '../data/models.dart';
import '../i18n/i18n.dart';
import 'format.dart';

// Figures derived from published results, ported from the website's src/lib/analytics.ts so
// both apps show the same numbers. Averages are volume-weighted: Σ(avg × sold) / Σ sold.
// Descriptive facts only; nothing here produces buy/sell/hold signals.

class Totals {
  const Totals({required this.sessions, required this.lots, required this.arrived, required this.sold, this.avg, this.min, this.max});

  final int sessions;
  final double lots;
  final double arrived;
  final double sold;
  final double? avg;
  final double? min;
  final double? max;
}

Totals totals(Iterable<AuctionRecord> records) {
  var weighted = 0.0, weight = 0.0, lots = 0.0, arrived = 0.0, sold = 0.0;
  double? min, max;
  var sessions = 0;
  for (final r in records) {
    sessions++;
    if (r.avg != null && r.sold != null && r.sold! > 0) {
      weighted += r.avg! * r.sold!;
      weight += r.sold!;
    }
    lots += r.lots ?? 0;
    arrived += r.arrived ?? 0;
    sold += r.sold ?? 0;
    if (r.min != null) min = min == null ? r.min : (r.min! < min ? r.min : min);
    if (r.max != null) max = max == null ? r.max : (r.max! > max ? r.max : max);
  }
  return Totals(sessions: sessions, lots: lots, arrived: arrived, sold: sold, avg: weight > 0 ? weighted / weight : null, min: min, max: max);
}

/// One auction day's totals.
class Day {
  const Day(this.key, this.totals);

  /// YYYY-MM-DD
  final String key;
  final Totals totals;

  double? get avg => totals.avg;
  double? get min => totals.min;
  double? get max => totals.max;
  int get sessions => totals.sessions;
}

/// Daily totals, oldest first.
List<Day> aggregateByDay(Iterable<AuctionRecord> records) {
  final groups = <String, List<AuctionRecord>>{};
  for (final r in records) {
    (groups[r.date] ??= []).add(r);
  }
  final keys = groups.keys.toList()..sort();
  return [for (final k in keys) Day(k, totals(groups[k]!))];
}

double? percentChange(double? current, double? previous) {
  if (current == null || previous == null || previous == 0) return null;
  return (current - previous) / previous * 100;
}

class LatestComparison {
  const LatestComparison({required this.latest, this.previous, this.change, this.changePct});

  final Day latest;
  final Day? previous;
  final double? change;
  final double? changePct;
}

/// Latest auction day against the previous auction day.
LatestComparison? latestComparison(List<Day> days) {
  if (days.isEmpty) return null;
  final latest = days.last;
  final previous = days.length > 1 ? days[days.length - 2] : null;
  final change = latest.avg != null && previous?.avg != null ? latest.avg! - previous!.avg! : null;
  return LatestComparison(latest: latest, previous: previous, change: change, changePct: percentChange(latest.avg, previous?.avg));
}

/// ISO date [n] days before [iso].
String daysBefore(String iso, int n) {
  final d = DateTime.parse('${iso}T00:00:00Z').subtract(Duration(days: n));
  return d.toIso8601String().substring(0, 10);
}

class WeekSummary {
  const WeekSummary({
    required this.from,
    required this.to,
    required this.thisWeekAvg,
    required this.thisWeekDays,
    this.lastWeekAvg,
    this.changePct,
    required this.upDays,
    required this.downDays,
    required this.flatDays,
    this.highDate,
    this.highAvg,
    this.lowDate,
    this.lowAvg,
    required this.weekDays,
  });

  final String from;
  final String to;
  final double? thisWeekAvg;
  final int thisWeekDays;
  final double? lastWeekAvg;
  final double? changePct;
  final int upDays;
  final int downDays;
  final int flatDays;
  final String? highDate;
  final double? highAvg;
  final String? lowDate;
  final double? lowAvg;

  /// Each auction day this week: daily average and % move from the previous auction day.
  final List<({String date, double? avg, double? pct})> weekDays;
}

const _weekLength = 7;

/// Daily moves smaller than this (in %) count as unchanged.
const _flatPct = 0.05;

/// The 7 calendar days ending on the latest auction date, against the 7 days before.
WeekSummary? weekSummary(List<AuctionRecord> records, List<Day> days) {
  if (days.isEmpty) return null;
  final to = days.last.key;
  final from = daysBefore(to, _weekLength - 1);
  final thisWeek = records.where((r) => r.date.compareTo(from) >= 0 && r.date.compareTo(to) <= 0).toList();
  if (thisWeek.isEmpty) return null;
  final lastFrom = daysBefore(to, 2 * _weekLength - 1);
  final lastTo = daysBefore(to, _weekLength);
  final lastWeek = records.where((r) => r.date.compareTo(lastFrom) >= 0 && r.date.compareTo(lastTo) <= 0).toList();
  final thisAvg = totals(thisWeek).avg;
  final lastAvg = lastWeek.isEmpty ? null : totals(lastWeek).avg;

  final weekDays = <({String date, double? avg, double? pct})>[];
  var up = 0, down = 0, flat = 0;
  String? highDate, lowDate;
  double? highAvg, lowAvg;
  for (var i = 0; i < days.length; i++) {
    final d = days[i];
    if (d.key.compareTo(from) < 0) continue;
    final pct = i > 0 ? percentChange(d.avg, days[i - 1].avg) : null;
    weekDays.add((date: d.key, avg: d.avg, pct: pct));
    if (pct != null) {
      if (pct > _flatPct) {
        up++;
      } else if (pct < -_flatPct) {
        down++;
      } else {
        flat++;
      }
    }
    if (d.avg != null) {
      if (highAvg == null || d.avg! > highAvg) {
        highAvg = d.avg;
        highDate = d.key;
      }
      if (lowAvg == null || d.avg! < lowAvg) {
        lowAvg = d.avg;
        lowDate = d.key;
      }
    }
  }

  return WeekSummary(
    from: from,
    to: to,
    thisWeekAvg: thisAvg,
    thisWeekDays: thisWeek.map((r) => r.date).toSet().length,
    lastWeekAvg: lastAvg,
    changePct: percentChange(thisAvg, lastAvg),
    upDays: up,
    downDays: down,
    flatDays: flat,
    highDate: highDate,
    highAvg: highAvg,
    lowDate: lowDate,
    lowAvg: lowAvg,
    weekDays: weekDays,
  );
}

/// Results for one auction date.
List<AuctionRecord> sessionsOn(List<AuctionRecord> records, String date) => records.where((r) => r.date == date).toList();

// ---------------------------------------------------------------------------------------
// Period grouping, filters and comparisons used by the Auctions, Compare, History and
// Sources pages (ported from the website's src/lib/analytics.ts).
// ---------------------------------------------------------------------------------------

enum Period { day, week, month, quarter, year }

String _two(int n) => n.toString().padLeft(2, '0');

/// Monday of the ISO week containing [iso], as YYYY-MM-DD.
String weekStart(String iso) {
  final d = DateTime.parse('${iso}T00:00:00Z');
  final monday = d.subtract(Duration(days: d.weekday - 1));
  return monday.toIso8601String().substring(0, 10);
}

String periodKey(String iso, Period p) => switch (p) {
      Period.day => iso,
      Period.week => weekStart(iso),
      Period.month => iso.substring(0, 7),
      Period.quarter => '${iso.substring(0, 4)}-Q${(int.parse(iso.substring(5, 7)) - 1) ~/ 3 + 1}',
      Period.year => iso.substring(0, 4),
    };

String periodLabel(String key, Period p) => switch (p) {
      Period.day => formatDate(key),
      Period.week => t('period.weekOf', {'date': formatDate(key)}),
      Period.month => '${monthName(int.parse(key.substring(5, 7)))} ${key.substring(0, 4)}',
      Period.quarter => t('period.quarterLabel', {'q': key.substring(6), 'year': key.substring(0, 4)}),
      Period.year => key,
    };

/// One period's totals.
class Agg {
  const Agg({required this.key, required this.label, required this.start, required this.end, required this.totals});

  final String key;
  final String label;

  /// First and last auction dates in the period.
  final String start;
  final String end;
  final Totals totals;

  double? get avg => totals.avg;
  double? get min => totals.min;
  double? get max => totals.max;
  double get sold => totals.sold;
  int get sessions => totals.sessions;
}

/// Totals per period, oldest first.
List<Agg> aggregateByPeriod(Iterable<AuctionRecord> records, Period p) {
  final groups = <String, List<AuctionRecord>>{};
  for (final r in records) {
    (groups[periodKey(r.date, p)] ??= []).add(r);
  }
  final out = [
    for (final e in groups.entries)
      () {
        final dates = e.value.map((r) => r.date).toList()..sort();
        return Agg(key: e.key, label: periodLabel(e.key, p), start: dates.first, end: dates.last, totals: totals(e.value));
      }(),
  ];
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

/// Records in a date range (inclusive) and/or for one auctioneer; empty values are ignored.
List<AuctionRecord> filterRecords(Iterable<AuctionRecord> records, {String? from, String? to, String? auctioneer}) => records
    .where((r) =>
        (from == null || from.isEmpty || r.date.compareTo(from) >= 0) &&
        (to == null || to.isEmpty || r.date.compareTo(to) <= 0) &&
        (auctioneer == null || auctioneer.isEmpty || r.auctioneer == auctioneer))
    .toList();

class AuctioneerSummary {
  const AuctioneerSummary(this.auctioneer, this.lastDate, this.totals);

  final String auctioneer;
  final String lastDate;
  final Totals totals;

  double? get avg => totals.avg;
  double? get min => totals.min;
  double? get max => totals.max;
  double get sold => totals.sold;
  double get lots => totals.lots;
  int get sessions => totals.sessions;
}

/// Totals per auctioneer, in the order each first appears.
List<AuctioneerSummary> auctioneerSummaries(Iterable<AuctionRecord> records) {
  final groups = <String, List<AuctionRecord>>{};
  for (final r in records) {
    (groups[r.auctioneer] ??= []).add(r);
  }
  return [
    for (final e in groups.entries)
      AuctioneerSummary(e.key, e.value.map((r) => r.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b), totals(e.value)),
  ];
}

/// Monthly weighted average for each year (null where a month had no auctions).
Map<int, List<double?>> monthlyByYear(Iterable<AuctionRecord> records) {
  final out = <int, List<double?>>{};
  for (final m in aggregateByPeriod(records, Period.month)) {
    final year = int.parse(m.key.substring(0, 4));
    (out[year] ??= List<double?>.filled(12, null))[int.parse(m.key.substring(5, 7)) - 1] = m.avg;
  }
  return out;
}

/// For each record id, the same auctioneer's most recent earlier average (null for their first).
Map<String, double?> previousSessionAvg(Iterable<AuctionRecord> records) {
  final byAuctioneer = <String, List<AuctionRecord>>{};
  for (final r in records) {
    (byAuctioneer[r.auctioneer] ??= []).add(r);
  }
  final out = <String, double?>{};
  for (final list in byAuctioneer.values) {
    list.sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : (int.tryParse(a.id) ?? 0).compareTo(int.tryParse(b.id) ?? 0);
    });
    double? last;
    for (final r in list) {
      out[r.id] = last;
      if (r.avg != null) last = r.avg;
    }
  }
  return out;
}

enum Health { ok, stale, failed, unknown }

/// How fresh the published data is: stale when the last check was over 26 hours ago.
Health healthOf(SyncStatus? status, [DateTime? now]) {
  if (status == null) return Health.unknown;
  if (status.result == 'failed') return Health.failed;
  final checked = DateTime.tryParse(status.checkedAt ?? '');
  if (checked == null) return Health.unknown;
  return (now ?? DateTime.now()).toUtc().difference(checked) > const Duration(hours: 26) ? Health.stale : Health.ok;
}

/// sold / arrived × 100, or null when arrivals are unknown.
double? soldShare(AuctionRecord r) => r.arrived == null || r.arrived == 0 || r.sold == null ? null : r.sold! / r.arrived! * 100;

/// [a] vs [b] with missing values always last; [descending] flips the order of real values.
int compareNullable(double? a, double? b, {bool descending = false}) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return descending ? b.compareTo(a) : a.compareTo(b);
}

String isoDay(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Sync log entries made on the IST day of [now] (default: now), in their original order.
/// Entries with a missing or unreadable time are left out.
List<SyncLogEntry> syncLogForToday(List<SyncLogEntry> log, {DateTime? now}) {
  final today = todayIst(now);
  return [
    for (final e in log)
      if (DateTime.tryParse(e.at) case final at? when todayIst(at) == today) e,
  ];
}
