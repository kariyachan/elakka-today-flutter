import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/repository.dart';
import 'data/settings.dart';
import 'i18n/i18n.dart';
import 'services/background.dart';
import 'services/notifications.dart';
import 'services/usage_stats.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';
import 'ui/settings_page.dart';
import 'ui/theme.dart';
import 'ui/widgets/startup_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(Settings(prefs), AuctionRepository(prefs), stats: UsageStats());
  await Notifications.init();
  await Background.init();
  runApp(ElakkaApp(state: state));
  // Development only: `?splash` (web) keeps the loading animation on screen for review.
  if (kDebugMode && Uri.base.queryParameters.containsKey('splash')) return;
  await state.start();
}

class ElakkaApp extends StatelessWidget {
  const ElakkaApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: t('app.name'),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          // The bee-to-flower splash over the app while it starts (Android and web).
          builder: (context, child) => StartupGate(child: child ?? const SizedBox.shrink()),
          // First launch: choose language, view and appearance. Afterwards the main screen,
          // rebuilt in full when the language changes (its text is read at build time).
          home: state.needsOnboarding ? const WelcomePage() : KeyedSubtree(key: ValueKey(state.lang), child: const HomePage()),
        ),
      ),
    );
  }
}
