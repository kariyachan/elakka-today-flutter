import '../i18n/i18n.dart';

// Display formatting: INR with Indian digit grouping (1,23,456), DD-MM-YYYY dates and IST
// times. Missing values show as "Unavailable", never as zero.

String unavailable() => t('common.unavailable');

/// Indian grouping for a run of digits: 1234567 → 12,34,567.
String groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// Number with Indian grouping and exactly [decimals] decimal places.
String formatNumber(num v, {int decimals = 0}) {
  final fixed = v.abs().toStringAsFixed(decimals);
  final dot = fixed.indexOf('.');
  final whole = dot < 0 ? fixed : fixed.substring(0, dot);
  final fraction = dot < 0 ? '' : fixed.substring(dot);
  final negative = v < 0 && fixed.replaceAll(RegExp('[0.]'), '').isNotEmpty;
  return '${negative ? '-' : ''}${groupIndian(whole)}$fraction';
}

/// Number with up to one decimal place, dropping a trailing ".0" (for kg).
String formatNumber1(num v) {
  final s = formatNumber(v, decimals: 1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

bool _missing(num? v) => v == null || v.isNaN;

/// ₹ price; [decimals] false rounds to the rupee.
String formatPrice(num? v, {bool decimals = true}) => _missing(v) ? unavailable() : '₹${formatNumber(v!, decimals: decimals ? 2 : 0)}';

String formatKg(num? v) => _missing(v) ? unavailable() : t('common.kgValue', {'v': formatNumber1(v!)});

String formatSignedPrice(num? v) {
  if (_missing(v)) return unavailable();
  final sign = v! > 0 ? '+' : (v < 0 ? '−' : '');
  return '$sign${formatPrice(v.abs())}';
}

/// YYYY-MM-DD → DD-MM-YYYY (string only; no timezone shifts).
String formatDate(String? iso) {
  if (iso == null || iso.length < 10) return unavailable();
  final p = iso.substring(0, 10).split('-');
  return p.length == 3 ? '${p[2]}-${p[1]}-${p[0]}' : unavailable();
}

const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _weekdaysMl = ['തിങ്കളാഴ്ച', 'ചൊവ്വാഴ്ച', 'ബുധനാഴ്ച', 'വ്യാഴാഴ്ച', 'വെള്ളിയാഴ്ച', 'ശനിയാഴ്ച', 'ഞായറാഴ്ച'];

/// Day name for an ISO date, e.g. "Monday".
String formatWeekday(String iso) {
  final d = DateTime.tryParse('${iso.substring(0, 10)}T00:00:00Z');
  if (d == null) return '';
  return (I18n.lang == Lang.ml ? _weekdaysMl : _weekdaysEn)[d.weekday - 1];
}

/// A UTC timestamp shifted to IST (UTC+5:30), as a "wall clock" DateTime.
DateTime toIst(DateTime utc) => utc.toUtc().add(const Duration(hours: 5, minutes: 30));

DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso);

String _two(int n) => n.toString().padLeft(2, '0');

String _clock(DateTime ist) {
  final h12 = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
  return '${_two(h12)}:${_two(ist.minute)} ${ist.hour < 12 ? 'am' : 'pm'}';
}

/// Today's date in IST as YYYY-MM-DD.
String todayIst([DateTime? now]) {
  final d = toIst(now ?? DateTime.now().toUtc());
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

/// Timestamp → "07:58 pm IST".
String formatTimeIst(String? iso) {
  final d = _parse(iso);
  return d == null ? unavailable() : '${_clock(toIst(d))} ${t('common.ist')}';
}

/// Timestamp → "30-11-2026 07:58 pm IST".
String formatDateTimeIst(String? iso) {
  final d = _parse(iso);
  if (d == null) return unavailable();
  final ist = toIst(d);
  return '${_two(ist.day)}-${_two(ist.month)}-${ist.year} ${_clock(ist)} ${t('common.ist')}';
}

/// Just the time when the timestamp falls on [isoDate] in IST; otherwise date and time.
String formatTimeOnDay(String? iso, String isoDate) {
  final d = _parse(iso);
  if (d == null) return unavailable();
  return todayIst(d) == isoDate ? formatTimeIst(iso) : formatDateTimeIst(iso);
}

const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsMl = ['ജനു', 'ഫെബ്രു', 'മാർ', 'ഏപ്രി', 'മേയ്', 'ജൂൺ', 'ജൂലൈ', 'ഓഗ', 'സെപ്റ്റ', 'ഒക്ടോ', 'നവ', 'ഡിസ'];

/// Short month name for 1–12 in the current language.
String monthName(int m) => m >= 1 && m <= 12 ? (I18n.lang == Lang.ml ? _monthsMl : _monthsEn)[m - 1] : '$m';

/// "▲ 1.23%" / "▼ 0.45%" / "0.00%"; empty for no value.
String signedPct(double? v) {
  if (v == null || !v.isFinite) return '';
  if (v == 0) return '0.00%';
  return '${v > 0 ? '▲' : '▼'} ${v.abs().toStringAsFixed(2)}%';
}
