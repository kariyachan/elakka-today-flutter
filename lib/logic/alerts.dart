import 'calculator.dart';
import 'format.dart';

// Price-alert rules, matching the website's src/lib/alertCore.ts. Alerts state facts about
// published prices only; they never suggest buying or selling.

const double maxAlertPrice = 100000;

/// Alert when the latest auction-day average is at or above / at or below a price (₹/kg).
class PriceAlert {
  const PriceAlert({this.above, this.below});

  final double? above;
  final double? below;

  Map<String, Object?> toJson() => {'above': above, 'below': below};

  /// A stored alert, or null if it's missing, has no price, or "below" isn't under "above".
  static PriceAlert? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    double? valid(Object? v) => v is num && v.isFinite && v > 0 && v <= maxAlertPrice ? v.toDouble() : null;
    final above = valid(raw['above']);
    final below = valid(raw['below']);
    if (above == null && below == null) return null;
    if (above != null && below != null && below >= above) return null;
    return PriceAlert(above: above, below: below);
  }
}

class AlertHit {
  const AlertHit({required this.above, required this.target, required this.avg, required this.date});

  /// true: at or above the target; false: at or below.
  final bool above;
  final double target;

  /// The average rounded to the rupee, as the app shows it.
  final double avg;
  final String date;

  /// Identifies a hit so each auction day notifies once per alert price.
  String get key => '$date|${above ? 'above' : 'below'}|${target.round()}';
}

/// Whether the day's average meets the alert. Compared in whole rupees, as displayed.
AlertHit? alertHit(PriceAlert? alert, {required String? date, required double? avg}) {
  if (alert == null || date == null || avg == null) return null;
  final shown = avg.roundToDouble();
  if (alert.above != null && shown >= alert.above!) return AlertHit(above: true, target: alert.above!, avg: shown, date: date);
  if (alert.below != null && shown <= alert.below!) return AlertHit(above: false, target: alert.below!, avg: shown, date: date);
  return null;
}

enum AlertFormError { empty, above, below, order }

/// Turn the two typed prices into an alert (whole rupees), or say which input is wrong.
({PriceAlert? alert, AlertFormError? error}) parseAlertForm(String aboveText, String belowText) {
  Object? price(String text) {
    if (text.trim().isEmpty) return null;
    final n = parseAmount(text);
    return n == null || n <= 0 || n > maxAlertPrice ? AlertFormError.above : n.roundToDouble();
  }

  final above = price(aboveText);
  final below = price(belowText);
  if (above is AlertFormError) return (alert: null, error: AlertFormError.above);
  if (below is AlertFormError) return (alert: null, error: AlertFormError.below);
  if (above == null && below == null) return (alert: null, error: AlertFormError.empty);
  if (above is double && below is double && below >= above) return (alert: null, error: AlertFormError.order);
  return (alert: PriceAlert(above: above as double?, below: below as double?), error: null);
}

/// Fill {price}, {target} and {date} in a notification template.
String fillAlertText(String template, AlertHit hit) => template
    .replaceAll('{price}', formatPrice(hit.avg, decimals: false))
    .replaceAll('{target}', formatPrice(hit.target, decimals: false))
    .replaceAll('{date}', formatDate(hit.date));
