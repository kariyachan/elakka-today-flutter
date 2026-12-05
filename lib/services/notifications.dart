import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../i18n/i18n.dart';
import 'web_notify_stub.dart' if (dart.library.js_interop) 'web_notify_web.dart';

/// Phone notifications (Android) for price alerts and price changes. On the web, price
/// alerts show inside the page, and price changes use browser notifications while the app
/// is open in a tab. Failures never break the app: the page still shows the prices.
class Notifications {
  Notifications._();

  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _channelId = 'price_alerts';
  static const _alertId = 1;
  static const _changeChannelId = 'price_changes';
  static const _changeId = 2;

  /// Status-bar icon (res/drawable/ic_stat_notify.xml): white on transparent, as Android
  /// requires. The launcher icon would show as a solid dot.
  static const _icon = 'ic_stat_notify';

  /// Tint for the icon in the notification shade (the app's green).
  static const _accent = Color(0xFF2F6B3A);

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
        settings: const InitializationSettings(android: AndroidInitializationSettings(_icon)),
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
  static Future<void> showAlert(String title, String body) =>
      _show(_alertId, _channelId, t('alert.channelName'), t('alert.channelDesc'), title, body);

  // --- Price changes: Android, or a browser with the Notification API ------------------

  /// Whether price-change notifications can be shown here.
  static bool get changeSupported => supported || webNotifySupported;

  /// Whether they are allowed (Android permission, or the site's browser permission).
  static Future<bool> changeEnabled() async => supported ? enabled() : webNotifyPermission() == 'granted';

  /// The user blocked notifications for the site; only the browser's settings can undo it.
  static bool get changeBlocked => !supported && webNotifyPermission() == 'denied';

  /// Ask for permission. Only call after a button tap.
  static Future<bool> requestChange() async => supported ? request() : await webNotifyRequest() == 'granted';

  /// Show (or replace) the price-change notification.
  static Future<void> showPriceChange(String title, String body) async {
    if (!supported) {
      webNotifyShow(title, body);
      return;
    }
    await _show(_changeId, _changeChannelId, t('change.channelName'), t('change.channelDesc'), title, body);
  }

  static Future<void> _show(int id, String channelId, String channelName, String channelDesc, String title, String body) async {
    if (!supported) return;
    await init();
    await _safely(() async {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDesc,
            importance: Importance.high,
            priority: Priority.high,
            icon: _icon,
            color: _accent,
          ),
        ),
      );
      return true;
    }, false);
  }
}
