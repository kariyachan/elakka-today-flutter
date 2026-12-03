import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../logic/spices_board.dart';
import 'models.dart';

/// Downloads the published price files and keeps the last good copy on the device, so the
/// app opens offline and a failed download never replaces good data.
class AuctionRepository {
  AuctionRepository(this._prefs, {http.Client? client}) : _client = client ?? http.Client();

  final SharedPreferences _prefs;
  final http.Client _client;

  static const _cacheKey = 'cache.auctions';
  static const _timeout = Duration(seconds: 30);

  Future<Map<String, dynamic>> _getJson(Uri url) async {
    // A query string defeats stale CDN/browser caches without needing custom headers.
    final busted = url.replace(queryParameters: {...url.queryParameters, 't': '${DateTime.now().millisecondsSinceEpoch ~/ 60000}'});
    final res = await _client.get(busted).timeout(_timeout);
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode} for ${url.path}', url);
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// The last copy saved on this device, if any.
  AuctionData? loadCached() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      final log = _prefs.getString(_logCacheKey);
      return decodeAuctions(jsonDecode(raw) as Map<String, dynamic>).withSyncLog(log == null ? const [] : decodeSyncLog(jsonDecode(log) as Map<String, dynamic>));
    } on FormatException {
      return null;
    }
  }

  Future<SyncStatus?> fetchStatus() async {
    try {
      return SyncStatus.fromJson(await _getJson(AppConfig.dataFile('status.json')));
    } on Exception {
      return null;
    }
  }

  /// Download the full price file (about 400 KB), the status and the sync log, and save them.
  Future<AuctionData> fetch() async {
    final results = await Future.wait([_getJson(AppConfig.dataFile('auctions.json')), fetchStatus(), _fetchSyncLog()]);
    final file = results[0] as Map<String, dynamic>;
    final status = results[1] as SyncStatus?;
    final log = results[2] as Map<String, dynamic>?;
    final data = decodeAuctions(file, status: status).withSyncLog(decodeSyncLog(log));
    if (data.valid.isNotEmpty) {
      await _prefs.setString(_cacheKey, jsonEncode(file));
      if (log != null) await _prefs.setString(_logCacheKey, jsonEncode(log));
    }
    return data;
  }

  static const _logCacheKey = 'cache.synclog';

  Future<Map<String, dynamic>?> _fetchSyncLog() async {
    try {
      return await _getJson(AppConfig.dataFile('sync-log.json'));
    } on Exception {
      return null; // the log is only shown on the Sources page
    }
  }

  // --- Direct check of the Spices Board (Android only) ------------------------------

  static const _seenKey = 'elakka.direct.seen';
  static const _lastDirectKey = 'elakka.direct.lastAt';

  /// Results on the Spices Board's latest-price page that [published] doesn't have yet,
  /// each with the time this device first saw it. Not used on the web, where the browser
  /// blocks reading another site. Checks at most once per [AppConfig.directMinGap] unless
  /// [force]; returns the remembered results in between. Never throws.
  Future<List<AuctionRecord>> fetchUnpublished(List<AuctionRecord> published, {bool force = false}) async {
    if (kIsWeb) return const [];
    final last = DateTime.tryParse(_prefs.getString(_lastDirectKey) ?? '');
    final now = DateTime.now().toUtc();
    final seen = _seen();
    List<AuctionRecord> latest;
    if (!force && last != null && now.difference(last) < AppConfig.directMinGap) {
      latest = _remembered(seen);
    } else {
      try {
        final res = await _client.get(AppConfig.spicesBoardLatest, headers: const {'Accept': 'text/html'}).timeout(_timeout);
        if (res.statusCode != 200) return _remembered(seen);
        latest = parseLatestPage(utf8.decode(res.bodyBytes, allowMalformed: true));
        await _prefs.setString(_lastDirectKey, now.toIso8601String());
      } on Exception {
        return _remembered(seen); // offline, timeout or layout change: rely on published data
      }
    }
    final extra = unpublished(latest, published);
    final stamped = [for (final r in extra) r.withSeenAt(seen[r.id]?['seenAt'] as String? ?? now.toIso8601String())];
    // Remember only what's still unpublished, so the list stays small.
    await _prefs.setString(_seenKey, jsonEncode({for (final r in stamped) r.id: _encode(r)}));
    return stamped;
  }

  Map<String, Map<String, dynamic>> _seen() {
    try {
      final raw = jsonDecode(_prefs.getString(_seenKey) ?? '{}') as Map<String, dynamic>;
      return raw.map((k, v) => MapEntry(k, v as Map<String, dynamic>));
    } on Object {
      return {};
    }
  }

  static Map<String, Object?> _encode(AuctionRecord r) => {
        'date': r.date,
        'auctioneer': r.auctioneer,
        'lots': r.lots,
        'arrived': r.arrived,
        'sold': r.sold,
        'max': r.max,
        'min': r.min,
        'avg': r.avg,
        'status': r.status,
        'seenAt': r.seenAt,
      };

  static List<AuctionRecord> _remembered(Map<String, Map<String, dynamic>> seen) => [
        for (final e in seen.entries)
          AuctionRecord(
            id: e.key,
            date: e.value['date'] as String,
            auctioneer: e.value['auctioneer'] as String,
            lots: (e.value['lots'] as num?)?.toDouble(),
            arrived: (e.value['arrived'] as num?)?.toDouble(),
            sold: (e.value['sold'] as num?)?.toDouble(),
            max: (e.value['max'] as num?)?.toDouble(),
            min: (e.value['min'] as num?)?.toDouble(),
            avg: (e.value['avg'] as num?)?.toDouble(),
            status: e.value['status'] as String? ?? 'ok',
          ),
      ];
}
