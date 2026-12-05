import '../i18n/i18n.dart';
import 'analytics.dart';
import 'format.dart';

// Price-change notifications: one each time a newly published auction result changes the
// latest auction day (a new day, or another auction on the same day). They state facts
// about published prices only; they never suggest buying or selling.

class PriceChange {
  const PriceChange({required this.date, required this.avg, required this.sessions, this.previousDate, this.previousAvg});

  /// Latest auction day, YYYY-MM-DD.
  final String date;

  /// That day's average, rounded to the rupee as the app shows it.
  final double avg;

  /// Auctions published for [date] so far.
  final int sessions;

  /// The auction day before, and its average (rounded), if known.
  final String? previousDate;
  final double? previousAvg;

  double? get change => previousAvg == null ? null : avg - previousAvg!;

  double? get changePct => previousAvg == null || previousAvg == 0 ? null : (avg - previousAvg!) / previousAvg! * 100;

  /// Identifies a published result: the day and how many auctions it has. A correction to
  /// figures already published keeps the key, so it doesn't notify again.
  String get key => '$date|$sessions';

  /// Whether this result is later than the one stored as [key] (null: nothing stored yet).
  /// Older data, e.g. a cached copy after a failed download, never counts as new.
  bool isNewerThan(String? key) {
    if (key == null) return true;
    final parts = key.split('|');
    final day = parts.first;
    final count = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final byDay = date.compareTo(day);
    return byDay > 0 || (byDay == 0 && sessions > count);
  }
}

/// The latest published result, or null while there is no average to report.
PriceChange? priceChangeOf(LatestComparison? comparison) {
  final avg = comparison?.latest.avg;
  if (comparison == null || avg == null || !avg.isFinite) return null;
  final previous = comparison.previous?.avg;
  return PriceChange(
    date: comparison.latest.key,
    avg: avg.roundToDouble(),
    sessions: comparison.latest.sessions,
    previousDate: comparison.previous?.key,
    previousAvg: previous != null && previous.isFinite ? previous.roundToDouble() : null,
  );
}

String _rupees(double v) => formatPrice(v, decimals: false);

/// "Cardamom ▲ ₹57 · ₹2,825/kg"
String priceChangeTitle(PriceChange p) {
  final change = p.change;
  final vars = {'price': _rupees(p.avg), 'change': _rupees((change ?? 0).abs())};
  if (change == null) return t('change.titleNew', vars);
  if (change > 0) return t('change.titleUp', vars);
  if (change < 0) return t('change.titleDown', vars);
  return t('change.titleSame', vars);
}

/// "04-12-2026 auction average ₹2,825/kg, ▲ ₹57 (2.1%) from 03-12-2026. …"
String priceChangeBody(PriceChange p) {
  final vars = {'price': _rupees(p.avg), 'date': formatDate(p.date)};
  final change = p.change;
  if (change == null || p.previousDate == null) return t('change.bodyFirst', vars);
  final arrow = change > 0 ? '▲' : (change < 0 ? '▼' : '');
  final pct = p.changePct == null ? '' : ' (${p.changePct!.abs().toStringAsFixed(1)}%)';
  final move = change == 0 ? t('change.unchanged') : '$arrow ${_rupees(change.abs())}$pct';
  return t('change.body', {...vars, 'move': move, 'prevDate': formatDate(p.previousDate)});
}
