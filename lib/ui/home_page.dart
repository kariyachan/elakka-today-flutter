import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import '../i18n/i18n.dart';
import '../logic/format.dart';
import '../state/app_state.dart';
import 'pages/compare_page.dart';
import 'pages/history_page.dart';
import 'pages/results_page.dart';
import 'pages/sources_page.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'views/detailed_view.dart';
import 'views/simple_view.dart';
import 'widgets/alert_card.dart';
import 'widgets/cardamom_art.dart';
import 'widgets/glass_nav.dart';
import 'widgets/common.dart';
import 'widgets/skeleton.dart';
import 'widgets/stats_consent.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _refresh(BuildContext context, AppState state) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await state.refresh(manual: true);
    messenger.showSnackBar(SnackBar(
      content: Text(switch (result) {
        RefreshResult.updated => t('app.updatedNow'),
        RefreshResult.unchanged => t('app.upToDate'),
        RefreshResult.failed => t('app.refreshFailed'),
      }),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    // Header and content share one centred column, so the logo lines up with the cards.
    final maxWidth = state.tab == 0 && state.view == ViewMode.simple ? 600.0 : 1000.0;
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      // The header is the page colour, so it blends in; content scrolling under it is
      // frosted, like the glass tab bar at the bottom.
      appBar: AppBar(
        // Transparent header: set the status bar icon colours explicitly (dark on light).
        systemOverlayStyle: systemBarsFor(Theme.of(context).brightness),
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(color: c.page.withValues(alpha: 0.8)),
          ),
        ),
        title: Padding(
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth + 8),
              child: Row(children: [
                const CardamomIcon(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(t('app.name'), overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink)),
                ),
                IconButton(tooltip: t('app.refresh'), onPressed: () => _refresh(context, state), icon: Icon(Icons.refresh_rounded, color: c.body)),
                // Language, view and appearance live in Settings (and are asked on first launch).
                IconButton(
                  tooltip: t('settings.title'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
                  icon: Icon(Icons.settings_outlined, color: c.body),
                ),
              ]),
            ),
          ),
        ),
      ),
      body: Builder(builder: (context) {
        // Inside the body, the top padding includes the header (it sits on top of the page).
        final top = MediaQuery.paddingOf(context).top;
        return RefreshIndicator(
          edgeOffset: top,
          onRefresh: () => _refresh(context, state),
          child: ListView(
            key: ValueKey('tab-${state.tab}'), // each tab opens at the top
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, GlassNavBar.reservedHeight(context) + 8),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (state.offline && state.data != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(color: const Color(0x33F59E0B), borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          t('offline.banner', {'time': formatDateTimeIst(state.data!.status?.checkedAt ?? state.data!.fetchedAt)}),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: c.ink),
                        ),
                      ),
                    if (state.load == LoadState.ready)
                      const AlertBanner(),
                    if (state.load == LoadState.ready && state.askStats)
                      const StatsPromptCard(),
                    _Body(state: state),
                  ]),
                ),
              ),
            ],
          ),
        );
      }),
      // Floating frosted-glass tab bar; pages scroll underneath it (extendBody).
      bottomNavigationBar: GlassNavBar(
        selectedIndex: state.tab,
        onSelected: state.openTab,
        items: [
          GlassNavItem(icon: Icons.wb_sunny_outlined, selectedIcon: Icons.wb_sunny_rounded, label: t('nav.today')),
          GlassNavItem(icon: Icons.gavel_outlined, selectedIcon: Icons.gavel_rounded, label: t('nav.auctions')),
          GlassNavItem(icon: Icons.leaderboard_outlined, selectedIcon: Icons.leaderboard_rounded, label: t('nav.compare')),
          GlassNavItem(icon: Icons.insights_outlined, selectedIcon: Icons.insights_rounded, label: t('nav.history')),
          GlassNavItem(icon: Icons.verified_outlined, selectedIcon: Icons.verified_rounded, label: t('nav.sources')),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    switch (state.load) {
      case LoadState.loading:
        // Shaped like the page that's coming, so the layout doesn't jump when prices arrive.
        return PageSkeleton(tab: state.tab, simple: state.view != ViewMode.full);
      case LoadState.error:
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('gate.errorTitle'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink)),
              const SizedBox(height: 6),
              Text(t('error.body'), style: TextStyle(color: c.body)),
              const SizedBox(height: 12),
              FilledButton(onPressed: state.retry, child: Text(t('error.retry'))),
            ],
          ),
        );
      case LoadState.ready:
        if (state.comparison == null) {
          return AppCard(child: Text(t('dash.empty'), style: TextStyle(color: c.muted)));
        }
        switch (state.tab) {
          case 1:
            return const ResultsPage();
          case 2:
            return const ComparePage();
          case 3:
            return const HistoryPage();
          case 4:
            return const SourcesPage();
        }
        return state.view == ViewMode.full ? const DetailedView() : const SimpleView();
    }
  }
}
