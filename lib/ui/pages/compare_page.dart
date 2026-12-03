import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';

// Compare: auctioneers side by side for one auction day or a date range, with a top-3
// podium, a chart and a leaderboard. Ported from the website's pages/Auctioneers.tsx.

enum _Mode { day, range }

enum _Sort { avgDesc, avgAsc, maxDesc, soldDesc, sessionsDesc, name }

const _medals = [Color(0xFFD4A017), Color(0xFF9AA3AE), Color(0xFFB87333)];

class ComparePage extends StatefulWidget {
  const ComparePage({super.key});

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  _Mode _mode = _Mode.day;
  String? _date;
  String? _from;
  String? _to;
  _Sort _sort = _Sort.avgDesc;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final valid = state.data!.valid;
    final dates = valid.map((r) => r.date).toSet().toList()..sort();
    final latest = dates.last;
    final date = _date ?? latest;
    final from = _from ?? daysBefore(latest, 365);
    final to = _to ?? latest;
    final records = _mode == _Mode.day ? filterRecords(valid, from: date, to: date) : filterRecords(valid, from: from, to: to);
    final summaries = auctioneerSummaries(records);
    final ranked = summaries.where((s) => s.avg != null).toList()..sort((a, b) => b.avg!.compareTo(a.avg!));
    final rank = {for (var i = 0; i < ranked.length; i++) ranked[i].auctioneer: i + 1};
    final overall = totals(records);
    final dayIndex = dates.indexOf(date);
    final prevDate = dayIndex > 0 ? dates[dayIndex - 1] : (dayIndex < 0 ? dates.lastWhere((d) => d.compareTo(date) < 0, orElse: () => '') : '');
    final nextDate = dayIndex >= 0 && dayIndex < dates.length - 1 ? dates[dayIndex + 1] : '';

    final presets = [(30, 'preset.30d'), (90, 'preset.90d'), (365, 'preset.1y'), (1095, 'preset.3y')];
    final activePreset = presets.where((p) => from == daysBefore(latest, p.$1) && to == latest).map((p) => p.$1).firstOrNull;

    final controls = AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segmented<_Mode>(
            expand: true,
            options: [(_Mode.day, t('cmp.modeDay')), (_Mode.range, t('cmp.modeRange'))],
            value: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          const SizedBox(height: 10),
          if (_mode == _Mode.day)
            Row(children: [
              IconButton.outlined(
                tooltip: t('cmp.prev'),
                onPressed: prevDate.isEmpty ? null : () => setState(() => _date = prevDate),
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 6),
              Expanded(child: DateButton(label: t('cmp.date'), value: date, first: dates.first, last: latest, onChanged: (v) => setState(() => _date = v))),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: t('cmp.next'),
                onPressed: nextDate.isEmpty ? null : () => setState(() => _date = nextDate),
                icon: const Icon(Icons.chevron_right),
              ),
            ])
          else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              DateButton(label: t('common.from'), value: from, first: dates.first, last: to, onChanged: (v) => setState(() => _from = v)),
              DateButton(label: t('common.to'), value: to, first: from, last: latest, onChanged: (v) => setState(() => _to = v)),
            ]),
            const SizedBox(height: 8),
            ChipChoices<int>(
              options: [for (final p in presets) (p.$1, t(p.$2))],
              selected: activePreset,
              onSelected: (n) => setState(() {
                _from = daysBefore(latest, n);
                _to = latest;
              }),
            ),
          ],
        ],
      ),
    );

    if (summaries.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageTitle(t('cmp.title'), subtitle: const PublishedBadge()),
        controls,
        const SizedBox(height: 12),
        AppCard(
          child: Column(children: [
            Text(_mode == _Mode.day ? t('cmp.noDay', {'date': formatDate(date)}) : t('cmp.noRange'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
            if (_mode == _Mode.day && prevDate.isNotEmpty)
              TextButton(onPressed: () => setState(() => _date = prevDate), child: Text(t('cmp.goTo', {'date': formatDate(prevDate)}))),
          ]),
        ),
      ]);
    }

    final top = ranked.isEmpty ? null : ranked.first;
    final bottom = ranked.length >= 2 ? ranked.last : null;
    final gap = top != null && bottom != null ? top.avg! - bottom.avg! : null;
    final sorted = [...summaries]..sort((a, b) => switch (_sort) {
          _Sort.avgDesc => compareNullable(a.avg, b.avg, descending: true),
          _Sort.avgAsc => compareNullable(a.avg, b.avg),
          _Sort.maxDesc => compareNullable(a.max, b.max, descending: true),
          _Sort.soldDesc => b.sold.compareTo(a.sold),
          _Sort.sessionsDesc => b.sessions != a.sessions ? b.sessions.compareTo(a.sessions) : compareNullable(a.avg, b.avg, descending: true),
          _Sort.name => a.auctioneer.toLowerCase().compareTo(b.auctioneer.toLowerCase()),
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(t('cmp.title'), subtitle: const PublishedBadge()),
        controls,
        const SizedBox(height: 12),
        // Podium
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.emoji_events_outlined, size: 18, color: _medals[0]),
              const SizedBox(width: 6),
              Text(t('cmp.podium'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink)),
            ]),
            const SizedBox(height: 10),
            for (final (i, s) in ranked.take(3).indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  _Medal(i + 1),
                  const SizedBox(width: 10),
                  Avatar(s.auctioneer, radius: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.auctioneer, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.ink)),
                      Text(
                        i == 0 ? tn('common.auctions', s.sessions) : t('cmp.gapToTop', {'amount': formatPrice(top!.avg! - s.avg!)}),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ]),
                  ),
                  Text(formatPrice(s.avg),
                      style: TextStyle(fontSize: i == 0 ? 17 : 14, fontWeight: FontWeight.w600, color: i == 0 ? c.accent : c.ink, fontFeatures: tabular)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        TileGrid(children: [
          StatTile(
            icon: Icons.groups_outlined,
            label: t('cmp.auctioneers'),
            value: '${summaries.length}',
            footnote: '${tn('common.auctions', overall.sessions)} · ${_mode == _Mode.day ? formatDate(date) : t('cmp.rangeNote', {'from': formatDate(from), 'to': formatDate(to)})}',
          ),
          StatTile(
            icon: Icons.unfold_more,
            label: t('cmp.spread'),
            value: gap == null ? t('cmp.gapNone') : formatPrice(gap),
            footnote: gap == null ? null : '${(gap / bottom!.avg! * 100).toStringAsFixed(2)}%',
          ),
          StatTile(icon: Icons.inventory_2_outlined, label: t('results.totalSold'), value: formatKg(overall.sold), footnote: t('results.dayAvg', {'price': formatPrice(overall.avg)})),
        ]),
        const SizedBox(height: 12),
        // Chart
        if (_mode == _Mode.day)
          SectionCard(
            title: t('cmp.chartDay', {'date': formatDate(date)}),
            child: Semantics(label: t('cmp.chartDayAria'), child: HBarChart(items: [for (final s in ranked) (s.auctioneer, s.avg!)])),
          )
        else
          _RangeChart(records: records, summaries: summaries),
        const SizedBox(height: 12),
        // Leaderboard
        SectionCard(
          title: t('cmp.leaderboard'),
          trailing: SortMenu<_Sort>(
            value: _sort,
            onChanged: (v) => setState(() => _sort = v),
            options: [
              (_Sort.avgDesc, t('sort.avgHigh')),
              (_Sort.avgAsc, t('sort.avgLow')),
              (_Sort.maxDesc, t('sort.maxHigh')),
              (_Sort.soldDesc, t('sort.sold')),
              (_Sort.sessionsDesc, t('sort.sessions')),
              (_Sort.name, t('sort.name')),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final s in sorted)
              _LeaderRow(
                summary: s,
                rank: rank[s.auctioneer],
                isRange: _mode == _Mode.range,
                barPct: s.avg == null
                    ? 0
                    : (top == null || bottom == null || top.avg == bottom.avg ? 100 : 25 + (s.avg! - bottom.avg!) / (top.avg! - bottom.avg!) * 75),
                sharePct: overall.sold > 0 ? s.sold / overall.sold * 100 : null,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => state.openResults(from: _mode == _Mode.day ? date : from, to: _mode == _Mode.day ? date : to),
                icon: const Icon(Icons.list_alt, size: 16),
                label: Text(t('cmp.sourceRecords')),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal(this.rank);

  final int rank;

  @override
  Widget build(BuildContext context) {
    final color = rank <= 3 ? _medals[rank - 1] : const Color(0xFF8A919C);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle, border: Border.all(color: color)),
      child: Text('$rank', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({required this.summary, required this.rank, required this.isRange, required this.barPct, required this.sharePct});

  final AuctioneerSummary summary;
  final int? rank;
  final bool isRange;
  final double barPct;
  final double? sharePct;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = summary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (rank == null) SizedBox(width: 24, child: Text('—', textAlign: TextAlign.center, style: TextStyle(color: c.muted))) else _Medal(rank!),
          const SizedBox(width: 8),
          Avatar(s.auctioneer),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.auctioneer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.ink)),
              Text('${tn('common.auctions', s.sessions)}${isRange ? ' · ${formatDate(s.lastDate)}' : ''}', style: TextStyle(fontSize: 11, color: c.muted)),
            ]),
          ),
          Text(formatPrice(s.avg), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink, fontFeatures: tabular)),
        ]),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) => Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 4,
              width: box.maxWidth * (barPct / 100).clamp(0, 1),
              decoration: BoxDecoration(color: rank == 1 ? c.accent : c.faint, borderRadius: BorderRadius.circular(2)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text('${formatPrice(s.min, decimals: false)} – ${formatPrice(s.max, decimals: false)}', style: TextStyle(fontSize: 11.5, color: c.muted)),
          const Spacer(),
          Flexible(
            child: Text(
              '${formatKg(s.sold)}${sharePct == null ? '' : ' · ${t('cmp.share', {'pct': sharePct!.toStringAsFixed(1)})}'}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.body),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Monthly average of the top 5 auctioneers by quantity sold.
class _RangeChart extends StatelessWidget {
  const _RangeChart({required this.records, required this.summaries});

  final List<AuctionRecord> records;
  final List<AuctioneerSummary> summaries;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final months = aggregateByPeriod(records, Period.month);
    final top = ([...summaries]..sort((a, b) => b.sold.compareTo(a.sold))).take(5).toList();
    final series = <LineSeries>[
      for (final (i, s) in top.indexed)
        () {
          final own = {for (final m in aggregateByPeriod(records.where((r) => r.auctioneer == s.auctioneer), Period.month)) m.key: m.avg};
          return LineSeries(name: s.auctioneer, values: [for (final m in months) own[m.key]], color: seriesColors[i % seriesColors.length], width: 2);
        }(),
    ];
    return SectionCard(
      title: t('cmp.chartRange', {'n': top.length}),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 12, runSpacing: 4, children: [
          for (final s in series)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 3, color: s.color),
              const SizedBox(width: 4),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(s.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c.body))),
            ]),
        ]),
        const SizedBox(height: 10),
        Semantics(label: t('cmp.chartRangeAria'), child: PriceLineChart(labels: [for (final m in months) m.label], series: series, height: 300)),
      ]),
    );
  }
}
