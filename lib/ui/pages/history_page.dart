import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';

// History: prices over time by day, week, month, quarter or year, with the trend, a
// year-over-year comparison and a table of figures. Ported from the website's
// pages/History.tsx.

const _pageSize = 20;
const _allFrom = '2014-01-01';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String? _from;
  String _to = '';
  String _auctioneer = '';
  Period _period = Period.month;
  bool _band = true;
  bool _volume = true;
  Set<int>? _years;
  int _page = 1;

  void _set(VoidCallback change) => setState(() {
        change();
        _page = 1;
      });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final data = state.data!;
    final valid = data.valid;
    final latest = valid.map((r) => r.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final from = _from ?? daysBefore(latest, 1095);
    final records = filterRecords(valid, from: from, to: _to, auctioneer: _auctioneer);
    final series = aggregateByPeriod(records, _period);
    final overall = totals(records);

    final ranges = [(91, 'range.3m'), (365, 'range.1y'), (1095, 'range.3y'), (1825, 'range.5y'), (0, 'range.all')];
    final activeRange = _to.isNotEmpty ? null : ranges.where((r) => from == (r.$1 == 0 ? _allFrom : daysBefore(latest, r.$1))).map((r) => r.$1).firstOrNull;
    final periodName = t('period.${_period.name}');

    final filters = AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ChipChoices<int>(
          options: [for (final r in ranges) (r.$1, t(r.$2))],
          selected: activeRange,
          onSelected: (n) => _set(() {
            _from = n == 0 ? _allFrom : daysBefore(latest, n);
            _to = '';
          }),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DateButton(label: t('common.from'), value: from, first: _allFrom, last: _to.isEmpty ? latest : _to, onChanged: (v) => _set(() => _from = v)),
          DateButton(label: t('common.to'), value: _to, first: from, last: latest, onChanged: (v) => _set(() => _to = v)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${t('hist.period')} ', style: TextStyle(fontSize: 12, color: c.muted)),
            SortMenu<Period>(
              value: _period,
              onChanged: (p) => _set(() => _period = p),
              options: [for (final p in Period.values) (p, t('period.${p.name}'))],
            ),
          ]),
          if (_to.isNotEmpty || _auctioneer.isNotEmpty || from != daysBefore(latest, 1095))
            TextButton(
              onPressed: () => _set(() {
                _from = _allFrom;
                _to = '';
                _auctioneer = '';
                _band = true;
                _volume = true;
              }),
              child: Text(t('common.clear')),
            ),
        ]),
        const SizedBox(height: 10),
        AuctioneerPicker(auctioneers: data.auctioneers, value: _auctioneer, onChanged: (v) => _set(() => _auctioneer = v)),
      ]),
    );

    if (series.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageTitle(t('hist.title'), subtitle: const PublishedBadge()),
        filters,
        const SizedBox(height: 12),
        AppCard(child: Text(t('hist.empty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted))),
      ]);
    }

    Agg? extreme(bool high) {
      Agg? best;
      for (final s in series) {
        final v = high ? s.max : s.min;
        if (v == null) continue;
        final b = best == null ? null : (high ? best.max : best.min);
        if (b == null || (high ? v > b : v < b)) best = s;
      }
      return best;
    }

    final hi = extreme(true);
    final lo = extreme(false);
    final movement = percentChange(series.last.avg, series.first.avg);
    final changes = [for (var i = 0; i < series.length; i++) i == 0 ? null : percentChange(series[i].avg, series[i - 1].avg)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(t('hist.title'), subtitle: const PublishedBadge()),
        filters,
        const SizedBox(height: 12),
        // Overview
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('hist.weightedAvg'), style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 4),
            Text(formatPrice(overall.avg), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w300, color: c.ink, fontFeatures: tabular)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (movement != null) ChangePill(value: movement, text: '${movement.abs().toStringAsFixed(2)}%'),
              Text('${series.first.label} → ${series.last.label}', style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
            Text(t('hist.results', {'n': formatNumber(records.length)}), style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 12),
            Text(t('hist.movement'), style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 4),
            Semantics(
              label: t('hist.trendAria', {'period': periodName}),
              child: Sparkline([for (final s in series) s.avg], color: movement == null ? c.accent : c.tone(movement)),
            ),
            if (hi != null && lo != null && overall.avg != null) ...[
              const SizedBox(height: 12),
              Text(t('hist.periodRange'), style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 6),
              RangeTrack(low: lo.min!, high: hi.max!, value: overall.avg!),
              const SizedBox(height: 4),
              Row(children: [
                Text(formatPrice(lo.min, decimals: false), style: TextStyle(fontSize: 12, color: c.body)),
                const Spacer(),
                Text(formatPrice(overall.avg, decimals: false), style: TextStyle(fontSize: 12, color: c.accent)),
                const Spacer(),
                Text(formatPrice(hi.max, decimals: false), style: TextStyle(fontSize: 12, color: c.body)),
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        TileGrid(children: [
          StatTile(icon: Icons.north_east, label: t('hist.highest'), value: formatPrice(hi?.max), footnote: hi?.label),
          StatTile(icon: Icons.south_east, label: t('hist.lowest'), value: formatPrice(lo?.min), footnote: lo?.label),
          StatTile(icon: Icons.inventory_2_outlined, label: t('results.totalSold'), value: formatKg(overall.sold)),
        ]),
        const SizedBox(height: 12),
        // Trend
        SectionCard(
          title: t('hist.trend', {'period': periodName}),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, children: [
              FilterChip(label: Text(t('chart.toggleBand')), selected: _band, onSelected: (v) => setState(() => _band = v), visualDensity: VisualDensity.compact),
              FilterChip(label: Text(t('chart.toggleVolume')), selected: _volume, onSelected: (v) => setState(() => _volume = v), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 10),
            Semantics(
              label: t('hist.trendAria', {'period': periodName}),
              child: PriceLineChart(
                labels: [for (final s in series) s.label],
                series: [LineSeries(name: t('chart.avg'), values: [for (final s in series) s.avg], color: c.accent, width: 2.25, fill: !_band)],
                bandLow: _band ? [for (final s in series) s.min] : null,
                bandHigh: _band ? [for (final s in series) s.max] : null,
                reference: overall.avg,
                height: 300,
                tooltipExtra: (i) => [
                  if (changes[i] != null) '${t('chart.vsPrev')}: ${signedPct(changes[i])}',
                  '${t('col.spread')}: ${formatPrice(series[i].min, decimals: false)} – ${formatPrice(series[i].max, decimals: false)}',
                  '${t('col.qtySold')}: ${formatKg(series[i].sold)}',
                  tn('common.auctions', series[i].sessions),
                ],
              ),
            ),
            if (_volume) ...[
              const SizedBox(height: 6),
              Text(t('chart.sold'), style: TextStyle(fontSize: 11, color: c.muted)),
              VolumeBars(
                values: [for (final s in series) s.sold / 1000],
                colors: [
                  for (final ch in changes) ch == null || ch == 0 ? c.accent.withValues(alpha: 0.25) : (ch > 0 ? c.up : c.down).withValues(alpha: 0.35),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Footnote(t('chart.periodAvg', {'price': formatPrice(overall.avg)})),
          ]),
        ),
        const SizedBox(height: 12),
        _YoyCard(state: state, auctioneer: _auctioneer, years: _years, onYears: (y) => setState(() => _years = y)),
        const SizedBox(height: 12),
        // Figures
        SectionCard(
          title: t('hist.figures', {'period': periodName}),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: _Figures(series: series, changes: changes, page: _page, onPage: (p) => setState(() => _page = p)),
        ),
      ],
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.series, required this.changes, required this.page, required this.onPage});

  final List<Agg> series;
  final List<double?> changes;
  final int page;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rows = [for (var i = series.length - 1; i >= 0; i--) (series[i], changes[i])];
    final pageCount = (rows.length / _pageSize).ceil().clamp(1, 1 << 30);
    final p = page.clamp(1, pageCount);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (s, ch) in rows.skip((p - 1) * _pageSize).take(_pageSize))
        Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.label, style: TextStyle(fontSize: 13, color: c.ink)),
                  Text(tn('common.auctions', s.sessions), style: TextStyle(fontSize: 11, color: c.muted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(formatPrice(s.avg), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.ink, fontFeatures: tabular)),
                ChangeText(ch, size: 11.5),
              ]),
            ]),
            const SizedBox(height: 2),
            Row(children: [
              Text('${formatPrice(s.min, decimals: false)} – ${formatPrice(s.max, decimals: false)}', style: TextStyle(fontSize: 11.5, color: c.muted)),
              const Spacer(),
              Text(formatKg(s.sold), style: TextStyle(fontSize: 11.5, color: c.muted)),
            ]),
          ]),
        ),
      Pager(page: p, pageCount: pageCount, total: rows.length, onPage: onPage),
    ]);
  }
}

/// Monthly average for selected years (all dates, filtered by auctioneer only).
class _YoyCard extends StatelessWidget {
  const _YoyCard({required this.state, required this.auctioneer, required this.years, required this.onYears});

  final AppState state;
  final String auctioneer;
  final Set<int>? years;
  final ValueChanged<Set<int>> onYears;

  @override
  Widget build(BuildContext context) {
    final byYear = monthlyByYear(filterRecords(state.data!.valid, auctioneer: auctioneer));
    final allYears = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
    if (allYears.isEmpty) return const SizedBox.shrink();
    final shown = (years ?? allYears.take(2).toSet()).where(byYear.containsKey).toList()..sort((a, b) => b.compareTo(a));
    final lead = shown.isEmpty ? null : shown.first;
    return SectionCard(
      title: t('hist.yoy'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final y in allYears)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: Text('$y'),
                  selected: shown.contains(y),
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) {
                    final next = {...shown};
                    on ? next.add(y) : next.remove(y);
                    onYears(next);
                  },
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        if (shown.isNotEmpty)
          Semantics(
            label: t('hist.yoyAria'),
            child: PriceLineChart(
              labels: [for (var m = 1; m <= 12; m++) monthName(m)],
              height: 260,
              series: [
                for (final (i, y) in shown.indexed)
                  LineSeries(
                    name: '$y',
                    values: byYear[y]!,
                    color: seriesColors[i % seriesColors.length].withValues(alpha: y == lead ? 1 : 0.75),
                    width: y == lead ? 2.5 : 1.5,
                    dots: y == lead,
                    fill: y == lead,
                  ),
              ],
            ),
          ),
        if (shown.length >= 2 && lead != null) Footnote(t('chart.vsYear', {'year': lead})),
      ]),
    );
  }
}
