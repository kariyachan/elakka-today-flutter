import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../i18n/i18n.dart';

/// Phone notifications for price alerts (Android). On the web the app shows alerts inside
/// the page instead, so these calls do nothing there. Failures never break the app: the
/// in-app banner still shows the alert.
class Notifications {
  Notifications._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _channelId = 'price_alerts';
  static const _alertId = 1;

  /// Set to false in widget tests, which have no notification plugin.
  @visibleForTesting
  static bool enabledOnThisPlatform = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get supported => enabledOnThisPlatform;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<T> _safely<T>(Future<T> Function() action, T fallback) async {
    try {
      return await action();
    } on MissingPluginException {
      return fallback; // e.g. unit tests, or a platform without the plugin
    } on PlatformException catch (e) {
      debugPrint('Notifications unavailable: ${e.message}');
      return fallback;
    }
  }

  static Future<void> init() async {
    if (!supported || _ready) return;
    _ready = await _safely(() async {
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      );
      return true;
    }, false);
  }

  /// Whether the user has allowed notifications for this app.
  static Future<bool> enabled() async {
    if (!supported) return false;
    await init();
    return _safely(() async => await _android?.areNotificationsEnabled() ?? false, false);
  }

  /// Ask for permission (Android 13+ shows a system prompt). Only call after a button tap.
  static Future<bool> request() async {
    if (!supported) return false;
    await init();
    return _safely(() async => await _android?.requestNotificationsPermission() ?? false, false);
  }

  /// Show (or replace) the price-alert notification.
  static Future<void> showAlert(String title, String body) async {
    if (!supported) return;
    await init();
    await _safely(() async {
      await _plugin.show(
        id: _alertId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            t('alert.channelName'),
            channelDescription: t('alert.channelDesc'),
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      return true;
    }, false);
  }
}
