import 'dart:convert';

import 'package:elakka_today/data/repository.dart';
import 'package:elakka_today/data/settings.dart';
import 'package:elakka_today/i18n/i18n.dart';
import 'package:elakka_today/main.dart';
import 'package:elakka_today/services/background.dart';
import 'package:elakka_today/services/notifications.dart';
import 'package:elakka_today/state/app_state.dart';
import 'package:elakka_today/ui/widgets/cardamom_art.dart';
import 'package:elakka_today/ui/widgets/skeleton.dart';
import 'package:elakka_today/ui/widgets/startup_gate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Widget tests: the whole app against fake price files (no network, no web view).

const _auctions = {
  'fetchedAt': '2026-11-30T14:28:00.000Z',
  'lastChangedAt': '2026-11-30T14:28:00.000Z',
  'auctioneers': ['IDUKKI Dist.TRADITIONAL CARDAMOM PRODUCER COMPANY Ltd', 'Spice More Trading Company, Kumily', 'Earlier Auctioneer'],
  'rows': [
    ['5970', '2026-11-30', 1, 230, 88671, 86731.8, 3331, 2252, 2872.81, 'ok'],
    ['5969', '2026-11-30', 0, 209, 51328.2, 49731, 3364, 2487, 2876.8, 'ok'],
    ['5968', '2026-11-28', 2, 200, 50000, 48000, 3300, 2400, 2873.45, 'ok'],
  ],
};
const _status = {'checkedAt': '2026-12-01T06:00:00.000Z', 'lastChangedAt': '2026-11-30T14:28:00.000Z', 'result': 'unchanged'};

Future<AppState> _pumpApp(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final client = MockClient((req) async {
    if (req.url.path.endsWith('auctions.json')) return http.Response(jsonEncode(_auctions), 200);
    if (req.url.path.endsWith('status.json')) return http.Response(jsonEncode(_status), 200);
    return http.Response('not found', 404);
  });
  final state = AppState(Settings(sp), AuctionRepository(sp, client: client), livePlayer: false);
  addTearDown(state.dispose);
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ElakkaApp(state: state));
  await tester.runAsync(state.start);
  await tester.pumpAndSettle();
  return state;
}

Finder _text(String s) => find.textContaining(s, findRichText: true);

void main() {
  setUp(() {
    Notifications.enabledOnThisPlatform = false;
    Background.enabledOnThisPlatform = false;
    StartupGate.enabled = false;
  });
  tearDown(() => I18n.lang = Lang.en);

  testWidgets('first run asks for language, view and appearance, then shows the chosen view', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en'});
    expect(_text('Welcome to Elakaya'), findsOneWidget);
    expect(_text('How would you like to see prices?'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing); // main screen not shown yet

    await tester.tap(find.text('Detailed'));
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.dark);
    await tester.scrollUntilVisible(find.text('Get started'), 200);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(state.settings.view, ViewMode.full);
    expect(_text('₹2,874.26'), findsWidgets); // weighted average of the two auctions
    expect(_text('across 2 auctioneers'), findsOneWidget);
    expect(_text('Auctioneers this day'), findsOneWidget);
    expect(tester.takeException(), isNull); // no layout overflow
  });

  testWidgets('first run: "Get started" is pinned at the top, no scrolling needed', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en'});
    expect(_text('Starting in 30s'), findsOneWidget);
    await tester.tap(find.byTooltip('Get started'));
    await tester.pumpAndSettle();
    expect(state.settings.view, ViewMode.full);
    expect(_text('Welcome to Elakaya'), findsNothing);
  });

  testWidgets('first run: opens by itself after 30 s without input, with Detailed view', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en'});
    await tester.pump(const Duration(seconds: 10));
    expect(_text('Starting in 20s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 19));
    expect(state.settings.view, isNull); // still choosing
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(state.settings.view, ViewMode.full);
    expect(_text('Welcome to Elakaya'), findsNothing);
  });

  testWidgets('first run: any tap restarts the 30 s countdown and keeps the choice', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en'});
    await tester.pump(const Duration(seconds: 20));
    await tester.tap(find.text('Simple'));
    await tester.pump();
    expect(_text('Starting in 30s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(state.settings.view, isNull); // 40 s in, but only 20 s since the tap
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(state.settings.view, ViewMode.simple);
  });

  group('first run: price-change notifications', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    late List<String> calls;

    setUp(() {
      Notifications.enabledOnThisPlatform = true;
      AndroidFlutterLocalNotificationsPlugin.registerWith(); // as the app's plugin registrant does
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'initialize' || 'requestNotificationsPermission' => true, // the visitor taps Allow
          'areNotificationsEnabled' => calls.contains('requestNotificationsPermission'),
          _ => null,
        };
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    testWidgets('on by default: asks for permission on "Get started" and turns them on', (tester) async {
      final state = await _pumpApp(tester, {'elakka.lang': 'en'});
      await tester.scrollUntilVisible(find.text('Notify me when prices change'), 200);
      expect(calls, isNot(contains('requestNotificationsPermission'))); // not before a tap
      await tester.scrollUntilVisible(find.text('Get started'), 200);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(calls, contains('requestNotificationsPermission'));
      expect(state.changeAlerts, isTrue);
      expect(state.settings.view, ViewMode.full); // Detailed is preselected
    });

    testWidgets('"Not now" leaves them off and asks nothing', (tester) async {
      final state = await _pumpApp(tester, {'elakka.lang': 'en'});
      await tester.scrollUntilVisible(find.text('Not now'), 200);
      await tester.ensureVisible(find.text('Not now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.scrollUntilVisible(find.text('Get started'), 200);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('requestNotificationsPermission')));
      expect(state.changeAlerts, isFalse);
      expect(state.settings.view, ViewMode.full);
    });
  });

  testWidgets('simple view: big price, highest and lowest, each auction', (tester) async {
    await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'});
    expect(_text('Latest cardamom auction price'), findsOneWidget);
    expect(find.text('₹2,874'), findsWidgets);
    expect(find.text('₹3,364'), findsWidgets);
    expect(find.text('₹2,252'), findsWidgets);
    expect(_text('Up ₹1 from the previous auction (28-11-2026)'), findsOneWidget);
    expect(_text('Spice More Trading Company, Kumily'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a met price alert shows the banner, and OK hides it', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple', 'elakka.alert': '{"above":2800,"below":null}'});
    expect(_text('Price alert: the latest auction average of ₹2,874 (30-11-2026) is at or above your alert price of ₹2,800.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(_text('is at or above your alert price'), findsNothing);
    expect(state.settings.alertDismissed, '2026-11-30|above|2800');
  });

  testWidgets('every tab opens without layout errors', (tester) async {
    await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'full'});
    for (final (label, heading) in const [
      ('Auctions', 'Auction results'),
      ('Compare', 'Auctioneer comparison'),
      ('History', 'Price history'),
      ('Sources', 'Data & sources'),
      ('Today', 'Today’s market'),
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(_text(heading), findsWidgets, reason: label);
      expect(tester.takeException(), isNull, reason: label);
    }
  });

  testWidgets('Compare opens the Auctions page filtered to the day', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'full'});
    await tester.tap(find.text('Compare').last);
    await tester.pumpAndSettle();
    expect(_text('Spice More Trading Company, Kumily'), findsWidgets);
    await tester.ensureVisible(find.text('Source records'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Source records'));
    await tester.pumpAndSettle();
    expect(state.tab, 1);
    expect(_text('2 auctions'), findsWidgets);
  });

  testWidgets('Settings changes view, language and appearance', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'});
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Detailed'));
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(state.view, ViewMode.full);
    expect(state.themeMode, ThemeMode.light);

    await tester.tap(find.text('മലയാളം'));
    await tester.pumpAndSettle();
    expect(state.lang, Lang.ml);
    expect(find.text('ക്രമീകരണങ്ങൾ'), findsOneWidget); // Settings stays open, now in Malayalam
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches to Malayalam', (tester) async {
    final state = await _pumpApp(tester, {'elakka.lang': 'en', 'elakka.view': 'simple'});
    state.setLang(Lang.ml);
    await tester.pumpAndSettle();
    expect(_text('ഏറ്റവും പുതിയ ഏലം ലേല വില'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('start-up: bee splash over the app, then page skeletons while prices load', (tester) async {
    StartupGate.enabled = true;
    StartupGate.firstFrameShown = () async {};
    SharedPreferences.setMockInitialValues({'elakka.lang': 'en', 'elakka.view': 'simple'});
    final sp = await SharedPreferences.getInstance();
    final state = AppState(Settings(sp), AuctionRepository(sp, client: MockClient((_) async => http.Response('', 404))), livePlayer: false);
    addTearDown(state.dispose);
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ElakkaApp(state: state)); // not started, so still loading
    expect(find.byType(BeeSplash), findsOneWidget);
    expect(find.byType(PageSkeleton), findsOneWidget); // the page is built underneath

    // Prices still loading: the splash leaves after its longest time, the skeleton stays.
    await tester.pump(StartupGate.maxShow);
    await tester.pump(); // the fade starts on this frame
    await tester.pump(StartupGate.fade);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(BeeSplash), findsNothing);
    expect(find.byType(PageSkeleton), findsOneWidget);

    // Every tab and both Today views have a skeleton that fits a phone.
    for (final full in [false, true]) {
      state.setView(full ? ViewMode.full : ViewMode.simple);
      for (var tab = 0; tab < 5; tab++) {
        state.openTab(tab);
        await tester.pump();
        expect(find.byType(PageSkeleton), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
