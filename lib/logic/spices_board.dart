import '../data/models.dart';

// Reads the Spices Board's small "Daily Price" page (latest results only), so the Android
// app can show a newly published auction before the Elakka Today website picks it up.
// Ported from the website's scripts/lib/normalize.mjs; the same validation rules apply.

const _months = {'jan': '01', 'feb': '02', 'mar': '03', 'apr': '04', 'may': '05', 'jun': '06', 'jul': '07', 'aug': '08', 'sep': '09', 'oct': '10', 'nov': '11', 'dec': '12'};

/// "01-Dec-2026" → "2026-12-01"; null if not in that format.
String? parseSourceDate(String raw) {
  final m = RegExp(r'^(\d{1,2})-([A-Za-z]{3})-(\d{4})$').firstMatch(raw.trim());
  final month = m == null ? null : _months[m.group(2)!.toLowerCase()];
  if (m == null || month == null) return null;
  return '${m.group(3)}-$month-${m.group(1)!.padLeft(2, '0')}';
}

/// A number as published: Indian grouping, stray spaces and malformed decimals
/// ("3169.59.00", "3666..00") are cleaned. [cleaned] is true when anything was changed.
({double? value, bool cleaned}) parseSourceNumber(String raw) {
  var s = raw.replaceAll(RegExp(r'[\s,]'), '').replaceAll(RegExp(r'\.{2,}'), '.');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  if (s.isEmpty) return (value: null, cleaned: false);
  final parts = s.split('.');
  if (parts.length > 2) s = '${parts[0]}.${parts[1]}';
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(s)) return (value: null, cleaned: true);
  return (value: double.parse(s), cleaned: s != raw);
}

String normalizeName(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

String _stripTags(String s) => s
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll(RegExp(r'&#0?39;|&apos;'), "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Rows of the "Daily Auction Price of Small Cardamom" table, validated like the website's
/// sync (invalid rows are dropped). Throws [FormatException] if the page layout changed.
List<AuctionRecord> parseLatestPage(String html) {
  final start = html.indexOf('Daily Auction Price of Small Cardamom');
  if (start < 0) throw const FormatException('Latest-price table not found; the page layout may have changed.');
  final end = html.indexOf('</table>', start);
  final section = html.substring(start, end < 0 ? html.length : end);
  final cellPattern = RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false);
  final records = <AuctionRecord>[];
  for (final tr in section.split(RegExp(r'<tr[^>]*>', caseSensitive: false)).skip(1)) {
    final cells = cellPattern.allMatches(tr).map((m) => _stripTags(m.group(1) ?? '')).toList();
    if (cells.length < 9) continue;
    final date = parseSourceDate(cells[1]);
    if (date == null) continue; // header row
    final record = _validated(date, normalizeName(cells[2]), cells.sublist(3, 9));
    if (record != null) records.add(record);
  }
  return records;
}

/// The website's validation rules (BR-005); null when the row can't be used in figures.
AuctionRecord? _validated(String date, String auctioneer, List<String> numbers) {
  final parsed = numbers.map(parseSourceNumber).toList();
  final cleaned = parsed.any((p) => p.cleaned);
  double? price(int i) => parsed[i].value == 0 ? null : parsed[i].value; // 0 = unavailable, never ₹0
  final lots = parsed[0].value, arrived = parsed[1].value, sold = parsed[2].value;
  final max = price(3), min = price(4), avg = price(5);
  final invalid = auctioneer.isEmpty ||
      avg == null ||
      sold == null ||
      sold <= 0 ||
      (max != null && avg > max) ||
      (min != null && min > avg) ||
      (arrived != null && sold > arrived * 1.001);
  if (invalid) return null;
  return AuctionRecord(
    id: 'latest:$date:${auctioneer.toUpperCase()}:$sold',
    date: date,
    auctioneer: auctioneer,
    lots: lots,
    arrived: arrived,
    sold: sold,
    max: max,
    min: min,
    avg: avg,
    status: cleaned ? 'cleaned' : 'ok',
  );
}

String _matchKey(AuctionRecord r) => [r.date, normalizeName(r.auctioneer).toUpperCase(), r.lots, r.sold, r.avg].join('|');

/// Results on the latest-price page that the published data doesn't have yet.
List<AuctionRecord> unpublished(List<AuctionRecord> latestPage, List<AuctionRecord> published) {
  final known = published.map(_matchKey).toSet();
  return latestPage.where((r) => !known.contains(_matchKey(r))).toList();
}
