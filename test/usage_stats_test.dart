import 'dart:convert';

import 'package:elakka_today/data/repository.dart';
import 'package:elakka_today/data/settings.dart';
import 'package:elakka_today/i18n/i18n.dart';
import 'package:elakka_today/main.dart';
import 'package:elakka_today/services/background.dart';
import 'package:elakka_today/services/notifications.dart';
import 'package:elakka_today/services/usage_stats.dart';
import 'package:elakka_today/state/app_state.dart';
import 'package:elakka_today/ui/widgets/startup_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Usage statistics stay off until the visitor allows them. Placeholder config values only.

class _FakeBackend implements StatsBackend {
  final calls = <String>[];

  @override
  Future<void> enable() async => calls.add('enable');

  @override
  Future<void> disable() async => calls.add('disable');

  @override
  Future<void> screen(String name) async => calls.add('screen:$name');
}

const _full = {
  'FIREBASE_API_KEY': 'test-web-key',
  'FIREBASE_ANDROID_API_KEY': '',
  'FIREBASE_PROJECT_ID': 'example-project',
  'FIREBASE_MESSAGING_SENDER_ID': '000000000000',
  'FIREBASE_AUTH_DOMAIN': 'example-project.firebaseapp.com',
  'FIREBASE_STORAGE_BUCKET': 'example-project.firebasestorage.app',
  'FIREBASE_WEB_APP_ID': '1:000000000000:web:0000000000000000',
  'FIREBASE_ANDROID_APP_ID': '1:000000000000:android:0000000000000000',
  'FIREBASE_MEASUREMENT_ID': 'G-TEST000000',
};

const _auctions = {
  'fetchedAt': '2026-11-30T14:28:00.000Z',
  'lastChangedAt': '2026-11-30T14:28:00.000Z',
  'auctioneers': ['Auctioneer A', 'Auctioneer B'],
  'rows': [
    ['5970', '2026-11-30', 1, 230, 88671, 86731.8, 3331, 2252, 2872.81, 'ok'],
    ['5969', '2026-11-30', 0, 209, 51328.2, 49731, 3364, 2487, 2876.8, 'ok'],
  ],
};

Future<AppState> _pumpApp(WidgetTester tester, Map<String, Object> prefs, UsageStats stats) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final client = MockClient((req) async {
    if (req.url.path.endsWith('auctions.json')) return http.Response(jsonEncode(_auctions), 200);
    return http.Response('not found', 404);
  });
  final state = AppState(Settings(sp), AuctionRepository(sp, client: client), livePlayer: false, stats: stats);
  addTearDown(state.dispose);
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ElakkaApp(state: state));
  await tester.runAsync(state.start);
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUp(() {
    Notifications.enabledOnThisPlatform = false;
    Background.enabledOnThisPlatform = false;
    StartupGate.enabled = false;
  });
  tearDown(() => I18n.lang = Lang.en);

  group('Firebase config from build values', () {
    test('web uses the web app ID and needs a measurement ID', () {
      final o = firebaseOptionsFrom(_full, web: true)!;
      expect(o.appId, '1:000000000000:web:0000000000000000');
      expect(o.apiKey, 'test-web-key');
      expect(o.measurementId, 'G-TEST000000');
      expect(firebaseOptionsFrom({..._full, 'FIREBASE_MEASUREMENT_ID': ' '}, web: true), isNull);
    });

    test('Android uses its own app ID and key, falling back to the web key', () {
      final o = firebaseOptionsFrom(_full, web: false)!;
      expect(o.appId, '1:000000000000:android:0000000000000000');
      expect(o.apiKey, 'test-web-key');
      expect(firebaseOptionsFrom({..._full, 'FIREBASE_ANDROID_API_KEY': 'test-android-key'}, web: false)!.apiKey, 'test-android-key');
      expect(firebaseOptionsFrom({..._full, 'FIREBASE_ANDROID_APP_ID': ''}, web: false), isNull);
    });

    test('no config means no statistics', () {
      for (final key in ['FIREBASE_API_KEY', 'FIREBASE_PROJECT_ID', 'FIREBASE_MESSAGING_SENDER_ID', 'FIREBASE_WEB_APP_ID']) {
        expect(firebaseOptionsFrom({..._full, key: ''}, web: true), isNull, reason: key);
      }
      expect(firebaseOptionsFrom(const {}, web: false), isNull);
      expect(UsageStats().available, isFalse); // tests are built without the values
    });
  });

  test('the choice is stored like the website does', () async {
    SharedPreferences.setMockInitialValues({SettingsKeys.stats: 'yes'});
    final settings = Settings(await SharedPreferences.getInstance());
    expect(settings.statsConsent, isNull);
    settings.statsConsent = true;
    expect(settings.prefs.getString(SettingsKeys.stats), 'granted');
    settings.statsConsent = false;
    expect(settings.prefs.getString(SettingsKeys.stats), 'denied');
  });

  test('nothing is sent before "Allow", and nothing after "No thanks"', () async {
    final backend = _FakeBackend();
    final stats = UsageStats(backend: backend);
    await stats.apply(null);
    await stats.screen('today');
    await stats.apply(false);
    expect(backend.calls, isEmpty);

    await stats.apply(true);
    await stats.screen('history');
    await stats.apply(false);
    await stats.screen('compare');
    expect(backend.calls, ['enable', 'screen:history', 'disable']);
  });

  testWidgets('the main screen asks once; "Allow" starts statistics and records screens', (tester) async {
    final backend = _FakeBackend();
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'}, UsageStats(backend: backend));
    expect(find.text('Usage statistics'), findsOneWidget);
    expect(backend.calls, isEmpty);

    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(state.settings.statsConsent, isTrue);
    expect(find.text('Usage statistics'), findsNothing);
    expect(backend.calls, ['enable', 'screen:today']);

    state.openTab(3);
    await tester.pumpAndSettle();
    expect(backend.calls.last, 'screen:history');
    expect(tester.takeException(), isNull);
  });

  testWidgets('"No thanks" sends nothing and the question goes away', (tester) async {
    final backend = _FakeBackend();
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'}, UsageStats(backend: backend));
    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    expect(state.settings.statsConsent, isFalse);
    expect(find.text('Usage statistics'), findsNothing);
    state.openTab(2);
    expect(backend.calls, isEmpty);
  });

  testWidgets('Settings can turn statistics off again', (tester) async {
    final backend = _FakeBackend();
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple', SettingsKeys.stats: 'granted'}, UsageStats(backend: backend));
    expect(backend.calls.first, 'enable'); // the saved "Allow" applies at start-up
    expect(find.text('Usage statistics'), findsNothing); // already answered

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('No thanks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    expect(state.settings.statsConsent, isFalse);
    expect(backend.calls.last, 'disable');
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a Firebase config the app never asks', (tester) async {
    await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'}, UsageStats.off());
    expect(find.text('Usage statistics'), findsNothing);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Usage statistics'), findsNothing);
  });
}
