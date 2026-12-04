import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'analytics_cookies_stub.dart' if (dart.library.js_interop) 'analytics_cookies_web.dart';

// Anonymous usage statistics (Google Analytics for Firebase), only after the visitor allows
// them. Nothing from Firebase is loaded or started before that: Firebase is initialised on
// the first "Allow", and on later launches only when the saved choice is "Allow".
//
// The Firebase config comes from build-time values, never from the source code:
//   flutter build apk --dart-define-from-file=dart_defines/firebase.json
// (copy dart_defines/firebase.example.json; see that file). Without them the app has no
// statistics and never asks.

/// Build-time Firebase values (empty when not supplied). Each must be a separate const read.
const Map<String, String> firebaseDefines = {
  'FIREBASE_API_KEY': String.fromEnvironment('FIREBASE_API_KEY'),
  'FIREBASE_ANDROID_API_KEY': String.fromEnvironment('FIREBASE_ANDROID_API_KEY'),
  'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
  'FIREBASE_MESSAGING_SENDER_ID': String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
  'FIREBASE_AUTH_DOMAIN': String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
  'FIREBASE_STORAGE_BUCKET': String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
  'FIREBASE_WEB_APP_ID': String.fromEnvironment('FIREBASE_WEB_APP_ID'),
  'FIREBASE_ANDROID_APP_ID': String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
  'FIREBASE_MEASUREMENT_ID': String.fromEnvironment('FIREBASE_MEASUREMENT_ID'),
};

/// Firebase options for the web build or the Android build, or null when a required value
/// is missing (then statistics are off).
FirebaseOptions? firebaseOptionsFrom(Map<String, String> env, {required bool web}) {
  String? v(String key) {
    final s = env[key]?.trim();
    return s == null || s.isEmpty ? null : s;
  }

  final projectId = v('FIREBASE_PROJECT_ID');
  final sender = v('FIREBASE_MESSAGING_SENDER_ID');
  final apiKey = web ? v('FIREBASE_API_KEY') : v('FIREBASE_ANDROID_API_KEY') ?? v('FIREBASE_API_KEY');
  final appId = web ? v('FIREBASE_WEB_APP_ID') : v('FIREBASE_ANDROID_APP_ID');
  final measurementId = v('FIREBASE_MEASUREMENT_ID');
  if (projectId == null || sender == null || apiKey == null || appId == null) return null;
  if (web && measurementId == null) return null;
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: sender,
    projectId: projectId,
    authDomain: web ? v('FIREBASE_AUTH_DOMAIN') : null,
    storageBucket: v('FIREBASE_STORAGE_BUCKET'),
    measurementId: web ? measurementId : null,
  );
}

/// Where the statistics go. Swapped for a fake in tests.
abstract class StatsBackend {
  Future<void> enable();
  Future<void> disable();
  Future<void> screen(String name);
}

class FirebaseStatsBackend implements StatsBackend {
  FirebaseStatsBackend(this.options);

  final FirebaseOptions options;
  FirebaseAnalytics? _analytics;

  /// Google signals and ad personalisation stay off (web: in the gtag config; Android: in
  /// the manifest and the consent call below).
  static const _webOptions = {
    'config': {'allow_google_signals': false, 'allow_ad_personalization_signals': false},
  };

  Future<FirebaseAnalytics> _start() async {
    final existing = _analytics;
    if (existing != null) return existing;
    final app = Firebase.apps.isEmpty ? await Firebase.initializeApp(options: options) : Firebase.app();
    final analytics = FirebaseAnalytics.instanceFor(app: app, webOptions: kIsWeb ? _webOptions : null);
    await analytics.setConsent(
      analyticsStorageConsentGranted: true,
      adStorageConsentGranted: false,
      adUserDataConsentGranted: false,
      adPersonalizationSignalsConsentGranted: false,
    );
    return _analytics = analytics;
  }

  @override
  Future<void> enable() async => (await _start()).setAnalyticsCollectionEnabled(true);

  @override
  Future<void> disable() async {
    final analytics = _analytics;
    if (analytics == null) {
      // Allowed before but not started in this session. On Android the SDK keeps the
      // "collection on" setting itself, so start it just to switch that off.
      if (kIsWeb) {
        clearAnalyticsCookies();
        return;
      }
      final started = await _start();
      await started.setAnalyticsCollectionEnabled(false);
      await started.resetAnalyticsData();
      return;
    }
    await analytics.setAnalyticsCollectionEnabled(false);
    if (kIsWeb) {
      clearAnalyticsCookies();
    } else {
      await analytics.resetAnalyticsData();
    }
  }

  @override
  Future<void> screen(String name) async {
    final analytics = _analytics;
    if (analytics != null) await analytics.logScreenView(screenName: name);
  }
}

/// Starts, stops and records statistics according to the visitor's choice. Every call is
/// safe to make when statistics are unavailable or not allowed: it does nothing.
class UsageStats {
  UsageStats({StatsBackend? backend}) : _backend = backend ?? _defaultBackend();

  /// Statistics that are never available (no Firebase config), e.g. for tests.
  UsageStats.off() : _backend = null;

  final StatsBackend? _backend;
  bool _on = false;

  static StatsBackend? _defaultBackend() {
    final options = firebaseOptionsFrom(firebaseDefines, web: kIsWeb);
    return options == null ? null : FirebaseStatsBackend(options);
  }

  /// True when this build has a Firebase config, so the app can offer statistics.
  bool get available => _backend != null;

  /// Apply a choice: true = allowed, false = refused, null = not asked yet (stays off).
  /// [wasAllowed] is true when the choice being replaced was "Allow", so collection is
  /// switched off and the collected data reset even if it didn't start in this session.
  Future<void> apply(bool? allowed, {bool wasAllowed = false}) async {
    final backend = _backend;
    if (backend == null) return;
    try {
      if (allowed == true) {
        await backend.enable();
        _on = true;
      } else if (_on || wasAllowed) {
        _on = false;
        await backend.disable();
      }
    } on Object catch (e) {
      // Statistics must never break the app (blocked by an ad blocker, offline, ...).
      _on = false;
      debugPrint('Usage statistics unavailable: $e');
    }
  }

  /// Record that a screen was opened (only while statistics are on).
  Future<void> screen(String name) async {
    final backend = _backend;
    if (backend == null || !_on) return;
    try {
      await backend.screen(name);
    } on Object catch (e) {
      debugPrint('Usage statistics: $e');
    }
  }
}
