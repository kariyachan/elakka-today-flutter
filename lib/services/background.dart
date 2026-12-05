import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/settings.dart';
import '../i18n/i18n.dart';
import '../logic/alerts.dart';
import '../logic/analytics.dart';
import 'notifications.dart';
import 'price_change_alerts.dart';

// Android background check for price alerts and price-change notifications, run by
// WorkManager about every 30 minutes (Android may delay it to save battery). It reads the
// tiny status file and downloads the prices only when they changed; if the website hasn't
// checked recently it also reads the Spices Board's latest-price page. A price alert
// notifies once per auction day; a price change once per newly published result.

const _taskName = 'elakka-price-alert';

@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await checkPriceAlert();
    } on Object catch (e) {
      debugPrint('Price alert check failed: $e');
    }
    return true; // never ask WorkManager to retry aggressively; the next run will check again
  });
}

/// One background check. Also used by tests.
Future<void> checkPriceAlert() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload(); // pick up changes made by the app since this isolate last ran
  final settings = Settings(prefs);
  final alert = settings.alert;
  if (alert == null && !settings.changeAlerts) return;
  I18n.lang = I18n.parse(settings.lang);

  final repo = AuctionRepository(prefs);
  var data = repo.loadCached();
  final status = await repo.fetchStatus();
  if (data == null || (status?.lastChangedAt != null && status!.lastChangedAt != data.lastChangedAt)) {
    try {
      data = await repo.fetch();
    } on Exception {
      if (data == null) return; // nothing to compare against yet
    }
  }
  final checked = DateTime.tryParse(status?.checkedAt ?? '');
  final stale = checked == null || DateTime.now().toUtc().difference(checked) > AppConfig.staleAfter;
  final extra = stale ? await repo.fetchUnpublished(data.valid) : const <AuctionRecord>[];
  final comparison = latestComparison(aggregateByDay(data.withExtra(extra).valid));

  await notifyPriceChange(settings, comparison);

  final latest = comparison?.latest;
  final hit = alertHit(alert, date: latest?.key, avg: latest?.avg);
  if (hit == null || hit.key == settings.alertNotified) return;

  final title = fillAlertText(t(hit.above ? 'alert.notifyTitleAbove' : 'alert.notifyTitleBelow'), hit);
  await Notifications.showAlert(title, fillAlertText(t('alert.notifyBody'), hit));
  settings.alertNotified = hit.key;
}

class Background {
  Background._();

  /// Set to false in widget tests, which have no WorkManager plugin.
  @visibleForTesting
  static bool enabledOnThisPlatform = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get supported => enabledOnThisPlatform;

  /// Run [action] on Android; a missing or failing scheduler never breaks the app (the
  /// in-app banner still shows alerts).
  static Future<void> _safely(Future<void> Function() action) async {
    if (!supported) return;
    try {
      await action();
    } on MissingPluginException {
      // e.g. unit tests
    } on PlatformException catch (e) {
      debugPrint('Background checks unavailable: ${e.message}');
    }
  }

  static Future<void> init() => _safely(() => Workmanager().initialize(backgroundDispatcher));

  /// Start (or keep) the periodic check while a price alert or price-change notifications
  /// are on.
  static Future<void> schedule() => _safely(() => Workmanager().registerPeriodicTask(
        _taskName,
        _taskName,
        frequency: AppConfig.backgroundInterval,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      ));

  static Future<void> cancel() => _safely(() => Workmanager().cancelByUniqueName(_taskName));
}
