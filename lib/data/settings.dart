import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../logic/alerts.dart';

/// Preferences saved on this device only. Key names are shared with the background task.
class SettingsKeys {
  SettingsKeys._();
  static const lang = 'elakka.lang';
  static const theme = 'elakka.theme';
  static const view = 'elakka.view';
  static const simpleKg = 'elakka.simpleKg';
  static const calcKg = 'elakka.calc.kg';
  static const calcCharges = 'elakka.calc.charges';
  static const alert = 'elakka.alert';
  static const alertDismissed = 'elakka.alertDismissed';
  static const alertNotified = 'elakka.alertNotified';
  static const changeAlerts = 'elakka.changeAlerts';
  static const changeNotified = 'elakka.changeNotified';
  static const liveCentre = 'elakka.live.centre';
  static const stats = 'elakka.stats';
}

enum ViewMode { simple, full }

class Settings {
  Settings(this.prefs);

  final SharedPreferences prefs;

  String? get lang => prefs.getString(SettingsKeys.lang);
  set lang(String? v) => _set(SettingsKeys.lang, v);

  /// 'light' | 'dark' | null (follow the phone)
  String? get theme => prefs.getString(SettingsKeys.theme);
  set theme(String? v) => _set(SettingsKeys.theme, v);

  ViewMode? get view => switch (prefs.getString(SettingsKeys.view)) {
        'simple' => ViewMode.simple,
        'full' => ViewMode.full,
        _ => null,
      };
  set view(ViewMode? v) => _set(SettingsKeys.view, v?.name);

  String get simpleKg => prefs.getString(SettingsKeys.simpleKg) ?? '';
  set simpleKg(String v) => _set(SettingsKeys.simpleKg, v);

  String get calcKg => prefs.getString(SettingsKeys.calcKg) ?? '';
  set calcKg(String v) => _set(SettingsKeys.calcKg, v);

  String get calcCharges => prefs.getString(SettingsKeys.calcCharges) ?? '';
  set calcCharges(String v) => _set(SettingsKeys.calcCharges, v);

  PriceAlert? get alert {
    final raw = prefs.getString(SettingsKeys.alert);
    if (raw == null) return null;
    try {
      return PriceAlert.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  set alert(PriceAlert? v) => _set(SettingsKeys.alert, v == null ? null : jsonEncode(v.toJson()));

  String? get alertDismissed => prefs.getString(SettingsKeys.alertDismissed);
  set alertDismissed(String? v) => _set(SettingsKeys.alertDismissed, v);

  String? get alertNotified => prefs.getString(SettingsKeys.alertNotified);
  set alertNotified(String? v) => _set(SettingsKeys.alertNotified, v);

  /// Notify each time a new auction result is published.
  bool get changeAlerts => prefs.getString(SettingsKeys.changeAlerts) == 'on';
  set changeAlerts(bool v) => _set(SettingsKeys.changeAlerts, v ? 'on' : null);

  /// The last result notified or seen ([PriceChange.key]), so each result notifies once.
  String? get changeNotified => prefs.getString(SettingsKeys.changeNotified);
  set changeNotified(String? v) => _set(SettingsKeys.changeNotified, v);

  /// Live auction centre picked last in the player ('bodi' or 'puttady'); null until one is picked.
  String? get liveCentre {
    final v = prefs.getString(SettingsKeys.liveCentre);
    return AppConfig.liveCentres.contains(v) ? v : null;
  }

  set liveCentre(String? v) => _set(SettingsKeys.liveCentre, AppConfig.liveCentres.contains(v) ? v : null);

  /// Usage statistics: true = allowed, false = refused, null = not asked yet. Same stored
  /// values as the website ('granted' / 'denied').
  bool? get statsConsent => switch (prefs.getString(SettingsKeys.stats)) {
        'granted' => true,
        'denied' => false,
        _ => null,
      };
  set statsConsent(bool? v) => _set(SettingsKeys.stats, v == null ? null : (v ? 'granted' : 'denied'));

  void _set(String key, String? value) {
    if (value == null) {
      prefs.remove(key);
    } else {
      prefs.setString(key, value);
    }
  }
}
