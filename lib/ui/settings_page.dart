import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../i18n/i18n.dart';
import '../services/notifications.dart';
import '../state/app_state.dart';
import 'about_page.dart';
import 'theme.dart';
import 'widgets/cardamom_art.dart';
import 'widgets/change_notifications.dart';
import 'widgets/common.dart';
import 'widgets/stats_consent.dart';

// First-run welcome (choose language, the Today view, appearance and price-change
// notifications) and the Settings page, which offers the same choices afterwards. Changes
// apply straight away.

/// One option card: icon, title and a short description; highlighted when selected.
class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.icon, required this.title, this.subtitle, required this.selected, required this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: selected ? c.accent : c.lineStrong, width: selected ? 1.5 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(children: [
              Icon(icon, color: selected ? c.accent : c.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12.5, color: c.muted)),
                ]),
              ),
              if (selected) Icon(Icons.check_circle, color: c.accent, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.c.body)),
        const SizedBox(height: 8),
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(height: 8), w],
      ]),
    );
  }
}

/// The three choices, shared by the welcome screen and Settings.
class _Choices extends StatelessWidget {
  const _Choices({required this.view, required this.onView});

  final ViewMode view;
  final ValueChanged<ViewMode> onView;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final mode = state.themeMode;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Group(title: t('chooser.language'), children: [
        _OptionTile(icon: Icons.translate, title: 'English', selected: state.lang == Lang.en, onTap: () => state.setLang(Lang.en)),
        _OptionTile(icon: Icons.translate, title: 'മലയാളം', subtitle: 'Malayalam', selected: state.lang == Lang.ml, onTap: () => state.setLang(Lang.ml)),
      ]),
      _Group(title: t('chooser.title'), children: [
        _OptionTile(icon: Icons.currency_rupee, title: t('view.simple'), subtitle: t('chooser.simpleDesc'), selected: view == ViewMode.simple, onTap: () => onView(ViewMode.simple)),
        _OptionTile(icon: Icons.bar_chart, title: t('view.full'), subtitle: t('chooser.fullDesc'), selected: view == ViewMode.full, onTap: () => onView(ViewMode.full)),
      ]),
      _Group(title: t('settings.theme'), children: [
        _OptionTile(icon: Icons.brightness_auto_outlined, title: t('settings.themeSystem'), selected: mode == ThemeMode.system, onTap: () => state.setThemeMode(ThemeMode.system)),
        _OptionTile(icon: Icons.light_mode_outlined, title: t('settings.themeLight'), selected: mode == ThemeMode.light, onTap: () => state.setThemeMode(ThemeMode.light)),
        _OptionTile(icon: Icons.dark_mode_outlined, title: t('settings.themeDark'), selected: mode == ThemeMode.dark, onTap: () => state.setThemeMode(ThemeMode.dark)),
      ]),
    ]);
  }
}

/// Usage statistics choice, on the welcome screen and in Settings. Neither option is
/// selected until the visitor picks one; only "Allow" turns statistics on.
class _StatsGroup extends StatelessWidget {
  const _StatsGroup();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final consent = state.statsConsent;
    return _Group(title: t('stats.title'), children: [
      Text(t('stats.prompt'), style: TextStyle(fontSize: 12.5, height: 1.4, color: context.c.muted)),
      _OptionTile(icon: Icons.insights_outlined, title: t('stats.allow'), subtitle: t('stats.allowDesc'), selected: consent == true, onTap: () => state.setStatsConsent(true)),
      _OptionTile(icon: Icons.block_outlined, title: t('stats.deny'), subtitle: t('stats.denyDesc'), selected: consent == false, onTap: () => state.setStatsConsent(false)),
      const Align(alignment: AlignmentDirectional.centerStart, child: PrivacyPolicyLink()),
    ]);
  }
}

/// Price-change notifications on the welcome screen: "Notify me" is selected to start with.
/// The permission is asked for when the visitor taps "Get started"; afterwards the switch is
/// in Settings.
class _NotifyGroup extends StatelessWidget {
  const _NotifyGroup({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _Group(title: t('change.title'), children: [
      _OptionTile(icon: Icons.notifications_active_outlined, title: t('onboard.notifyOn'), subtitle: t('onboard.notifyOnDesc'), selected: on, onTap: () => onChanged(true)),
      _OptionTile(icon: Icons.notifications_off_outlined, title: t('onboard.notifyOff'), subtitle: t('onboard.notifyOffDesc'), selected: !on, onTap: () => onChanged(false)),
    ]);
  }
}

/// Shown once, on the first launch. "Get started" is pinned at the top right so it is
/// reachable without scrolling on small phones, and the app opens by itself with the current
/// choices after [autoStartAfter] without a touch, scroll or key press (each one restarts the
/// countdown).
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  static const autoStartAfter = Duration(seconds: 30);

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  ViewMode _view = ViewMode.full;
  bool _notify = true;
  bool _starting = false;
  Timer? _ticker;
  int _secondsLeft = WelcomePage.autoStartAfter.inSeconds;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted || _starting) return;
    if (_secondsLeft <= 1) {
      _start(AppScope.of(context));
    } else {
      setState(() => _secondsLeft--);
    }
  }

  /// The visitor is still choosing: start the countdown again.
  void _restartCountdown() {
    if (_starting || _secondsLeft == WelcomePage.autoStartAfter.inSeconds) return;
    setState(() => _secondsLeft = WelcomePage.autoStartAfter.inSeconds);
  }

  /// Turn on price-change notifications if chosen (and allowed), then open the app. A refused
  /// permission leaves them off; the visitor can try again in Settings.
  Future<void> _start(AppState state) async {
    if (_starting) return;
    _ticker?.cancel();
    setState(() => _starting = true);
    if (_notify && Notifications.changeSupported && await Notifications.requestChange()) {
      await state.setChangeAlerts(true);
    }
    state.setView(_view);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsFor(Theme.of(context).brightness),
      child: Scaffold(
        body: SafeArea(
          // Any touch, scroll or key press means the visitor is still choosing.
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _restartCountdown(),
            onPointerSignal: (_) => _restartCountdown(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Pinned: reachable without scrolling on small phones.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          _starting ? '' : t('onboard.autoStart', {'n': _secondsLeft}),
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: t('onboard.start'),
                        onPressed: _starting ? null : () => _start(state),
                        icon: const Icon(Icons.arrow_forward),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: [
                        const Center(child: CardamomIcon(size: 56)),
                        const SizedBox(height: 12),
                        Text(t('onboard.title'), textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: c.ink)),
                        const SizedBox(height: 6),
                        Text(t('onboard.subtitle'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.4)),
                        const SizedBox(height: 24),
                        _Choices(view: _view, onView: (v) => setState(() => _view = v)),
                        if (Notifications.changeSupported) _NotifyGroup(on: _notify, onChanged: (v) => setState(() => _notify = v)),
                        if (state.statsAvailable) const _StatsGroup(),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 50,
                          child: FilledButton(onPressed: _starting ? null : () => _start(state), child: Text(t('onboard.start'), style: const TextStyle(fontSize: 16))),
                        ),
                        const SizedBox(height: 14),
                        Footnote(t('common.published'), align: TextAlign.center),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings, reached from the ⋮ menu.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    return Scaffold(
      appBar: AppBar(title: Text(t('settings.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Choices(view: state.view ?? ViewMode.full, onView: state.setView),
                _Group(title: t('settings.notifications'), children: const [ChangeNotifications()]),
                if (state.statsAvailable) const _StatsGroup(),
                Divider(color: c.line),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline),
                  title: Text(t('app.about')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AboutPage())),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
