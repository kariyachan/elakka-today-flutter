// Selling-value estimate: quantity × price, with optional charges the user enters.
// The result is an estimate, never a confirmed sale value.

class CalcLimits {
  CalcLimits._();
  static const double maxKg = 1000000;
  static const double maxPricePerKg = 100000;
  static const double maxChargesPct = 100;
}

/// Parse a number typed by a user: allows Indian digit grouping ("1,250.5") and spaces.
double? parseAmount(String raw) {
  final s = raw.replaceAll(RegExp(r'[,\s]'), '');
  if (s.isEmpty || !RegExp(r'^\d*\.?\d+$').hasMatch(s)) return null;
  final n = double.tryParse(s);
  return n != null && n.isFinite ? n : null;
}

enum EstimateError { quantity, price, charges }

class Estimate {
  const Estimate({required this.kg, required this.pricePerKg, required this.chargesPct, required this.gross, required this.charges, required this.net});

  final double kg;
  final double pricePerKg;
  final double chargesPct;
  final double gross;
  final double charges;
  final double net;
}

double _round2(double n) => (n * 100).roundToDouble() / 100;

/// Returns the estimate, or which input is invalid.
({Estimate? estimate, EstimateError? error}) estimateValue(double? kg, double? pricePerKg, [double? chargesPct = 0]) {
  if (kg == null || kg <= 0 || kg > CalcLimits.maxKg) return (estimate: null, error: EstimateError.quantity);
  if (pricePerKg == null || pricePerKg <= 0 || pricePerKg > CalcLimits.maxPricePerKg) return (estimate: null, error: EstimateError.price);
  final pct = chargesPct ?? 0;
  if (pct < 0 || pct > CalcLimits.maxChargesPct) return (estimate: null, error: EstimateError.charges);
  final gross = _round2(kg * pricePerKg);
  final charges = _round2(gross * pct / 100);
  return (estimate: Estimate(kg: kg, pricePerKg: pricePerKg, chargesPct: pct, gross: gross, charges: charges, net: _round2(gross - charges)), error: null);
}

/// Value (after any charges) at the day's lowest, average and highest prices.
({double? low, double? avg, double? high}) valuesAtRates(double kg, {double? low, double? avg, double? high, double chargesPct = 0}) {
  double? at(double? price) => estimateValue(kg, price, chargesPct).estimate?.net;
  return (low: at(low), avg: at(avg), high: at(high));
}
