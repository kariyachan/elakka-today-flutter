// Shapes of the files published by the Elakka Today website (data/auctions.json,
// data/status.json and data/sync-log.json), written by its sync script from the Spices
// Board's results.

/// One auctioneer's published result for one auction. Prices in ₹/kg, quantities in kg.
class AuctionRecord {
  const AuctionRecord({
    required this.id,
    required this.date,
    required this.auctioneer,
    this.lots,
    this.arrived,
    this.sold,
    this.max,
    this.min,
    this.avg,
    this.status = 'ok',
    this.issues = const [],
    this.seenAt,
  });

  final String id;

  /// ISO date, YYYY-MM-DD.
  final String date;
  final String auctioneer;
  final double? lots;
  final double? arrived;
  final double? sold;
  final double? max;
  final double? min;
  final double? avg;

  /// ok | cleaned | invalid | duplicate
  final String status;

  /// Notes from the data checks (in English), e.g. why a record was excluded.
  final List<String> issues;

  /// When the website first found this result (ISO). The source gives no auction time.
  final String? seenAt;

  bool get isValid => status == 'ok' || status == 'cleaned';

  /// Read straight from the Spices Board's latest-price page; not yet in the published data.
  bool get isUnpublished => id.startsWith('latest:');

  AuctionRecord withSeenAt(String? time) => AuctionRecord(
        id: id,
        date: date,
        auctioneer: auctioneer,
        lots: lots,
        arrived: arrived,
        sold: sold,
        max: max,
        min: min,
        avg: avg,
        status: status,
        issues: issues,
        seenAt: time,
      );
}

class SyncStatus {
  const SyncStatus({this.checkedAt, this.lastChangedAt, this.result, this.mode, this.lastFullFetchAt, this.consecutiveFailures});

  factory SyncStatus.fromJson(Map<String, dynamic> json) => SyncStatus(
        checkedAt: json['checkedAt'] as String?,
        lastChangedAt: json['lastChangedAt'] as String?,
        result: json['result'] as String?,
        mode: json['mode'] as String?,
        lastFullFetchAt: json['lastFullFetchAt'] as String?,
        consecutiveFailures: (json['consecutiveFailures'] as num?)?.toInt(),
      );

  final String? checkedAt;
  final String? lastChangedAt;

  /// updated | unchanged | failed
  final String? result;

  /// quick | full
  final String? mode;
  final String? lastFullFetchAt;
  final int? consecutiveFailures;
}

/// One entry of data/sync-log.json: a full download or a failed check.
class SyncLogEntry {
  const SyncLogEntry({required this.at, required this.success, this.reason, this.error, this.sourceRows, this.added, this.updated, this.latestAuctionDate});

  factory SyncLogEntry.fromJson(Map<String, dynamic> j) => SyncLogEntry(
        at: j['at'] as String? ?? '',
        success: j['status'] == 'success',
        reason: j['reason'] as String?,
        error: j['error'] as String?,
        sourceRows: (j['sourceRows'] as num?)?.toInt(),
        added: (j['added'] as num?)?.toInt(),
        updated: (j['updated'] as num?)?.toInt(),
        latestAuctionDate: j['latestAuctionDate'] as String?,
      );

  final String at;
  final bool success;
  final String? reason;
  final String? error;
  final int? sourceRows;
  final int? added;
  final int? updated;
  final String? latestAuctionDate;
}

class StatusCounts {
  const StatusCounts({this.total = 0, this.ok = 0, this.cleaned = 0, this.invalid = 0, this.duplicate = 0});

  factory StatusCounts.fromJson(Map<String, dynamic>? j) => StatusCounts(
        total: (j?['total'] as num?)?.toInt() ?? 0,
        ok: (j?['ok'] as num?)?.toInt() ?? 0,
        cleaned: (j?['cleaned'] as num?)?.toInt() ?? 0,
        invalid: (j?['invalid'] as num?)?.toInt() ?? 0,
        duplicate: (j?['duplicate'] as num?)?.toInt() ?? 0,
      );

  final int total, ok, cleaned, invalid, duplicate;
}

class AuctionData {
  const AuctionData({
    required this.fetchedAt,
    required this.lastChangedAt,
    required this.all,
    required this.valid,
    this.status,
    this.auctioneers = const [],
    this.counts = const StatusCounts(),
    this.sourceName = 'Spices Board India',
    this.sourcePage = '',
    this.sourceUrl = '',
    this.syncLog = const [],
  });

  final String fetchedAt;
  final String lastChangedAt;

  /// All records, newest first, including excluded ones.
  final List<AuctionRecord> all;

  /// Records that passed validation; the only ones used in figures.
  final List<AuctionRecord> valid;
  final SyncStatus? status;

  /// Auctioneer names, alphabetical.
  final List<String> auctioneers;
  final StatusCounts counts;
  final String sourceName;
  final String sourcePage;
  final String sourceUrl;

  /// Full downloads and failed checks, newest first.
  final List<SyncLogEntry> syncLog;

  AuctionData _copy({List<AuctionRecord>? all, List<AuctionRecord>? valid, SyncStatus? status, List<SyncLogEntry>? syncLog}) => AuctionData(
        fetchedAt: fetchedAt,
        lastChangedAt: lastChangedAt,
        all: all ?? this.all,
        valid: valid ?? this.valid,
        status: status ?? this.status,
        auctioneers: auctioneers,
        counts: counts,
        sourceName: sourceName,
        sourcePage: sourcePage,
        sourceUrl: sourceUrl,
        syncLog: syncLog ?? this.syncLog,
      );

  AuctionData withStatus(SyncStatus? s) => _copy(status: s);

  AuctionData withSyncLog(List<SyncLogEntry> log) => _copy(syncLog: log);

  /// This data plus results read straight from the Spices Board that aren't published yet.
  AuctionData withExtra(List<AuctionRecord> extra) => extra.isEmpty ? this : _copy(all: [...extra, ...all], valid: [...extra, ...valid]);
}

double? _num(Object? v) => v is num ? v.toDouble() : null;

/// Decode the compact auctions.json format:
/// rows are [id, date, auctioneerIndex, lots, arrived, sold, max, min, avg, status, issues?].
AuctionData decodeAuctions(Map<String, dynamic> file, {SyncStatus? status}) {
  final auctioneers = (file['auctioneers'] as List<dynamic>? ?? const []).map((a) => '$a').toList();
  final seenAt = (file['seenAt'] as Map<String, dynamic>?) ?? const {};
  final rows = (file['rows'] as List<dynamic>? ?? const []);
  final source = file['source'] as Map<String, dynamic>?;
  final all = <AuctionRecord>[];
  for (final raw in rows) {
    if (raw is! List<dynamic> || raw.length < 10) continue;
    final id = '${raw[0]}';
    final index = raw[2];
    all.add(AuctionRecord(
      id: id,
      date: '${raw[1]}',
      auctioneer: index is int && index >= 0 && index < auctioneers.length ? auctioneers[index] : 'Unknown',
      lots: _num(raw[3]),
      arrived: _num(raw[4]),
      sold: _num(raw[5]),
      max: _num(raw[6]),
      min: _num(raw[7]),
      avg: _num(raw[8]),
      status: '${raw[9]}',
      issues: raw.length > 10 && raw[10] is List<dynamic> ? (raw[10] as List<dynamic>).map((i) => '$i').toList() : const [],
      seenAt: seenAt[id] as String?,
    ));
  }
  return AuctionData(
    fetchedAt: file['fetchedAt'] as String? ?? '',
    lastChangedAt: file['lastChangedAt'] as String? ?? '',
    all: all,
    valid: all.where((r) => r.isValid).toList(),
    status: status,
    auctioneers: [...auctioneers]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
    counts: StatusCounts.fromJson(file['counts'] as Map<String, dynamic>?),
    sourceName: source?['name'] as String? ?? 'Spices Board India',
    sourcePage: source?['page'] as String? ?? '',
    sourceUrl: source?['url'] as String? ?? '',
  );
}

List<SyncLogEntry> decodeSyncLog(Map<String, dynamic>? file) =>
    [for (final e in (file?['entries'] as List<dynamic>? ?? const [])) if (e is Map<String, dynamic>) SyncLogEntry.fromJson(e)];
