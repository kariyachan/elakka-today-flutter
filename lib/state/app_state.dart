import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/settings.dart';
import '../i18n/i18n.dart';
import '../logic/alerts.dart';
import '../logic/analytics.dart';
import '../logic/spices_board.dart';
import '../services/background.dart';
import '../services/notifications.dart';
import '../services/price_change_alerts.dart';
import '../services/usage_stats.dart';

enum LoadState { loading, ready, error }

enum RefreshResult { updated, unchanged, failed }

/// Everything the screens need: the prices, derived figures and the visitor's settings.
class AppState extends ChangeNotifier {
  AppState(this.settings, this.repo, {this.livePlayer = true, UsageStats? stats}) : stats = stats ?? UsageStats.off() {
    I18n.lang = I18n.parse(settings.lang ?? _deviceLang());
    // Statistics start only if the visitor allowed them earlier.
    if (settings.statsConsent == true) this.stats.apply(true).then((_) => this.stats.screen(_tabNames[tab]));
  }

  final Settings settings;
  final AuctionRepository repo;

  /// Anonymous usage statistics, off until the visitor allows them.
  final UsageStats stats;

  /// Show the live auction stream (turned off in widget tests, which have no web view).
  final bool livePlayer;

  LoadState load = LoadState.loading;
  String? error;
  AuctionData? data;

  /// True while showing the copy saved on the device because the download failed.
  bool offline = false;

  List<Day> days = const [];
  LatestComparison? comparison;
  WeekSummary? week;
  List<AuctionRecord> sessions = const [];

  Timer? _poll;
  bool _busy = false;

  static String _deviceLang() => WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ml' ? 'ml' : 'en';

  // --- Settings ------------------------------------------------------------------

  Lang get lang => I18n.lang;
  void setLang(Lang l) {
    I18n.lang = l;
    settings.lang = l.name;
    notifyListeners();
  }

  ThemeMode get themeMode => switch (settings.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
  /// Light, dark, or [ThemeMode.system] to follow the phone.
  void setThemeMode(ThemeMode mode) {
    settings.theme = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => null,
    };
    notifyListeners();
  }

  /// True until the visitor has made their first-run choices (view, language, theme).
  bool get needsOnboarding => settings.view == null;

  /// Usage statistics can be offered (this build has a Firebase config).
  bool get statsAvailable => stats.available;

  /// true = allowed, false = refused, null = not asked yet.
  bool? get statsConsent => settings.statsConsent;

  /// Show the one-time question on the main screen (for people who skipped it, or who
  /// set the app up before statistics existed).
  bool get askStats => statsAvailable && statsConsent == null && !needsOnboarding;

  void setStatsConsent(bool allowed) {
    final was = settings.statsConsent;
    if (was == allowed) return;
    settings.statsConsent = allowed;
    notifyListeners();
    stats.apply(allowed, wasAllowed: was == true).then((_) {
      if (allowed) stats.screen(_tabNames[tab]);
    });
  }

  // --- Navigation ----------------------------------------------------------------

  /// Bottom-bar tab: 0 Today, 1 Auctions, 2 Compare, 3 History, 4 Sources.
  int tab = 0;

  /// Filter handed to the Auctions page when another page opens it.
  ({String? from, String? to, String? auctioneer})? resultsFilter;

  /// Screen names sent with usage statistics, by tab.
  static const _tabNames = ['today', 'auctions', 'compare', 'history', 'sources'];

  void openTab(int i) {
    if (i != tab) stats.screen(_tabNames[i]);
    tab = i;
    notifyListeners();
  }

  /// Open the Auctions page filtered to a date range and/or auctioneer.
  void openResults({String? from, String? to, String? auctioneer}) {
    resultsFilter = (from: from, to: to, auctioneer: auctioneer);
    if (tab != 1) stats.screen(_tabNames[1]);
    tab = 1;
    notifyListeners();
  }

  ViewMode? get view => settings.view;
  void setView(ViewMode v) {
    settings.view = v;
    notifyListeners();
  }

  // --- Data ----------------------------------------------------------------------

  /// The website's published data, and results read straight from the Spices Board that
  /// it doesn't have yet (Android only). [data] is the two together.
  AuctionData? _published;
  List<AuctionRecord> _extra = const [];

  void _derive(AuctionData published) {
    _published = published;
    _extra = unpublished(_extra, published.valid); // drop any the website has caught up on
    final d = published.withExtra(_extra);
    data = d;
    days = aggregateByDay(d.valid);
    comparison = latestComparison(days);
    week = weekSummary(d.valid, days);
    sessions = comparison == null ? const [] : sessionsOn(d.valid, comparison!.latest.key);
  }

  /// When the prices last changed: the website's update, or a result this device read
  /// straight from the Spices Board, whichever is later.
  String? get updatedAt {
    var latest = _published?.lastChangedAt;
    for (final r in _extra) {
      if (r.seenAt != null && (latest == null || r.seenAt!.compareTo(latest) > 0)) latest = r.seenAt;
    }
    return latest;
  }

  bool get _publishedIsStale {
    final checked = DateTime.tryParse(_published?.status?.checkedAt ?? _published?.fetchedAt ?? '');
    return checked == null || DateTime.now().toUtc().difference(checked) > AppConfig.staleAfter;
  }

  /// On Android, when the website hasn't checked recently, read the Spices Board's
  /// latest-price page directly. Returns true if it found results not shown before.
  Future<bool> _checkDirect({bool force = false}) async {
    final published = _published;
    if (published == null || (!force && !_publishedIsStale)) return false;
    final before = _extra.map((r) => r.id).toSet();
    _extra = await repo.fetchUnpublished(published.valid, force: force);
    _derive(published);
    notifyListeners();
    return _extra.any((r) => !before.contains(r.id));
  }

  Future<void> start() async {
    final cached = repo.loadCached();
    if (cached != null && cached.valid.isNotEmpty) {
      _derive(cached);
      load = LoadState.ready;
      notifyListeners();
    }
    await _download(initial: true);
    await _checkDirect();
    // The visitor sees the latest price now: no notification for it later.
    if (settings.changeAlerts) markPriceChangeSeen(settings, comparison);
    _poll?.cancel();
    _poll = Timer.periodic(AppConfig.pollInterval, (_) => refresh());
  }

  Future<bool> _download({bool initial = false}) async {
    try {
      final previous = _published?.lastChangedAt;
      final fresh = await repo.fetch();
      _derive(fresh);
      offline = false;
      load = LoadState.ready;
      notifyListeners();
      return previous != null && previous != fresh.lastChangedAt;
    } on Object catch (e) {
      if (data != null) {
        offline = true;
        load = LoadState.ready;
      } else {
        load = LoadState.error;
        error = '$e';
      }
      notifyListeners();
      if (!initial) rethrow;
      return false;
    }
  }

  /// Check the small status file; download the prices only when they changed. On Android,
  /// also look at the Spices Board directly when the website is behind ([manual] = the
  /// visitor asked, so don't wait for the usual gap between direct checks).
  Future<RefreshResult> refresh({bool manual = false}) async {
    if (_busy) return RefreshResult.unchanged;
    _busy = true;
    try {
      if (_published == null) {
        await _download();
        await _checkDirect(force: manual);
        return RefreshResult.updated;
      }
      final status = await repo.fetchStatus();
      if (status == null) {
        final direct = await _checkDirect(force: manual);
        offline = !direct && _extra.isEmpty;
        notifyListeners();
        return direct ? RefreshResult.updated : RefreshResult.failed;
      }
      var updated = false;
      if (status.lastChangedAt != null && status.lastChangedAt != _published!.lastChangedAt) {
        updated = await _download();
      } else {
        offline = false;
        _derive(_published!.withStatus(status));
        notifyListeners();
      }
      final direct = await _checkDirect(force: manual);
      if (updated || direct) await notifyPriceChange(settings, comparison);
      return updated || direct ? RefreshResult.updated : RefreshResult.unchanged;
    } on Object {
      return RefreshResult.failed;
    } finally {
      _busy = false;
    }
  }

  /// Try again after a failed first load.
  Future<void> retry() async {
    load = LoadState.loading;
    notifyListeners();
    await _download(initial: true);
  }

  // --- Price alert -----------------------------------------------------------------

  PriceAlert? get alert => settings.alert;

  AlertHit? get alertHitNow {
    final latest = comparison?.latest;
    return alertHit(alert, date: latest?.key, avg: latest?.avg);
  }

  Future<void> setAlert(PriceAlert? a) async {
    settings.alert = a;
    notifyListeners();
    if (a == null) {
      if (!settings.changeAlerts) await Background.cancel();
    } else if (await Notifications.enabled()) {
      await Background.schedule();
    }
  }

  // --- Price-change notifications ------------------------------------------------------

  bool get changeAlerts => settings.changeAlerts;

  /// Turn price-change notifications on or off. Ask for permission first (after a tap); the
  /// price on screen now counts as seen, so the first notification is for the next result.
  Future<void> setChangeAlerts(bool on) async {
    settings.changeAlerts = on;
    if (on) markPriceChangeSeen(settings, comparison);
    notifyListeners();
    if (on) {
      await Background.schedule();
    } else if (alert == null) {
      await Background.cancel();
    }
  }

  /// The banner was seen (or dismissed): don't notify again for this hit.
  void markAlertSeen(AlertHit hit) {
    settings.alertNotified = hit.key;
  }

  void dismissAlert(AlertHit hit) {
    settings.alertDismissed = hit.key;
    settings.alertNotified = hit.key;
    notifyListeners();
  }

  bool isDismissed(AlertHit hit) => settings.alertDismissed == hit.key;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }
}

/// Makes [AppState] available to the widget tree and rebuilds dependants on change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
