import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';

// Auctions: every published result, filterable by date range and auctioneer, with summary
// tiles. Ported from the website's pages/Results.tsx (cards instead of a wide table).

enum _Sort { dateDesc, dateAsc, avgDesc, avgAsc, maxDesc, soldDesc, name }

const _pageSize = 25;

class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  String _from = '';
  String _to = '';
  String _auctioneer = '';
  bool _excluded = false;
  _Sort _sort = _Sort.dateDesc;
  int _page = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final f = state.resultsFilter;
    if (f != null) {
      // Opened from another page with a filter: apply it once.
      _from = f.from ?? '';
      _to = f.to ?? '';
      _auctioneer = f.auctioneer ?? '';
      _page = 1;
      state.resultsFilter = null;
    }
  }

  void _set(VoidCallback change) => setState(() {
        change();
        _page = 1;
      });

  List<AuctionRecord> _sorted(List<AuctionRecord> rows) {
    int byDate(AuctionRecord a, AuctionRecord b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : (int.tryParse(a.id) ?? 0).compareTo(int.tryParse(b.id) ?? 0);
    }

    int thenNewest(int c, AuctionRecord a, AuctionRecord b) => c != 0 ? c : b.date.compareTo(a.date);
    final list = [...rows];
    switch (_sort) {
      case _Sort.dateDesc:
        list.sort((a, b) => byDate(b, a));
      case _Sort.dateAsc:
        list.sort(byDate);
      case _Sort.avgDesc:
        list.sort((a, b) => thenNewest(compareNullable(a.avg, b.avg, descending: true), a, b));
      case _Sort.avgAsc:
        list.sort((a, b) => thenNewest(compareNullable(a.avg, b.avg), a, b));
      case _Sort.maxDesc:
        list.sort((a, b) => thenNewest(compareNullable(a.max, b.max, descending: true), a, b));
      case _Sort.soldDesc:
        list.sort((a, b) => thenNewest(compareNullable(a.sold, b.sold, descending: true), a, b));
      case _Sort.name:
        list.sort((a, b) => thenNewest(a.auctioneer.toLowerCase().compareTo(b.auctioneer.toLowerCase()), a, b));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final c = context.c;
    final latest = data.valid.isEmpty ? '' : data.valid.map((r) => r.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final source = _excluded ? data.all : data.valid;
    final rows = _sorted(filterRecords(source, from: _from, to: _to, auctioneer: _auctioneer));
    final validRows = rows.where((r) => r.isValid).toList();
    final summary = totals(validRows);
    final days = validRows.map((r) => r.date).toSet().length;
    final prevAvg = previousSessionAvg(data.valid);
    final pageCount = (rows.length / _pageSize).ceil().clamp(1, 1 << 30);
    final page = _page.clamp(1, pageCount);
    final pageRows = rows.skip((page - 1) * _pageSize).take(_pageSize).toList();
    final grouped = _sort == _Sort.dateDesc || _sort == _Sort.dateAsc;

    final quick = <(String, String, String)>[
      ('latest', latest, latest),
      ('7d', daysBefore(latest, 6), ''),
      ('30d', daysBefore(latest, 29), ''),
      ('90d', daysBefore(latest, 89), ''),
      ('1y', daysBefore(latest, 364), ''),
      ('all', '', ''),
    ];
    final activeQuick = quick.where((q) => q.$2 == _from && q.$3 == _to).map((q) => q.$1).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(_auctioneer.isEmpty ? t('results.title') : _auctioneer, subtitle: const PublishedBadge()),
        // Filters
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('results.quick'), style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 6),
              ChipChoices<String>(
                options: [for (final q in quick) (q.$1, t('range.${q.$1}'))],
                selected: activeQuick,
                onSelected: (k) {
                  final q = quick.firstWhere((x) => x.$1 == k);
                  _set(() {
                    _from = q.$2;
                    _to = q.$3;
                  });
                },
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                DateButton(label: t('common.from'), value: _from, last: _to.isEmpty ? latest : _to, onChanged: (v) => _set(() => _from = v)),
                DateButton(label: t('common.to'), value: _to, first: _from.isEmpty ? null : _from, last: latest, onChanged: (v) => _set(() => _to = v)),
                if (_from.isNotEmpty || _to.isNotEmpty || _auctioneer.isNotEmpty)
                  TextButton(
                    onPressed: () => _set(() {
                      _from = '';
                      _to = '';
                      _auctioneer = '';
                    }),
                    child: Text(t('common.clear')),
                  ),
              ]),
              const SizedBox(height: 10),
              AuctioneerPicker(auctioneers: data.auctioneers, value: _auctioneer, onChanged: (v) => _set(() => _auctioneer = v)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _excluded,
                onChanged: (v) => _set(() => _excluded = v),
                title: Text(t('results.showExcluded'), style: TextStyle(fontSize: 13, color: c.body)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Summary tiles
        TileGrid(children: [
          StatTile(icon: Icons.receipt_long_outlined, label: t('results.records'), value: formatNumber(rows.length), footnote: tn('common.auctionDays', days)),
          StatTile(icon: Icons.scale_outlined, label: t('results.weightedAvg'), value: formatPrice(summary.avg), valueColor: c.accent),
          StatTile(
            icon: Icons.swap_vert,
            label: t('results.range'),
            value: summary.min == null || summary.max == null ? t('common.unavailable') : null,
            child: summary.min == null || summary.max == null || summary.avg == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(children: [
                      RangeTrack(low: summary.min!, high: summary.max!, value: summary.avg!),
                      const SizedBox(height: 4),
                      Row(children: [
                        Text(formatPrice(summary.min, decimals: false), style: TextStyle(fontSize: 12, color: c.body)),
                        const Spacer(),
                        Text(formatPrice(summary.max, decimals: false), style: TextStyle(fontSize: 12, color: c.body)),
                      ]),
                    ]),
                  ),
          ),
          StatTile(
            icon: Icons.inventory_2_outlined,
            label: t('results.totalSold'),
            value: formatKg(summary.sold),
            footnote: summary.arrived > 0 ? t('results.arrivedOf', {'qty': formatKg(summary.arrived)}) : null,
            child: summary.arrived > 0
                ? Padding(padding: const EdgeInsets.only(top: 6), child: MeterBar(pct: summary.sold / summary.arrived * 100, width: double.infinity))
                : null,
          ),
        ]),
        const SizedBox(height: 12),
        SectionCard(
          title: t('results.section'),
          trailing: SortMenu<_Sort>(
            value: _sort,
            onChanged: (v) => _set(() => _sort = v),
            options: [
              (_Sort.dateDesc, t('sort.newest')),
              (_Sort.dateAsc, t('sort.oldest')),
              (_Sort.avgDesc, t('sort.avgHigh')),
              (_Sort.avgAsc, t('sort.avgLow')),
              (_Sort.maxDesc, t('sort.maxHigh')),
              (_Sort.soldDesc, t('sort.sold')),
              (_Sort.name, t('sort.name')),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: rows.isEmpty
              ? Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(t('results.empty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < pageRows.length; i++) ...[
                      if (grouped && (i == 0 || pageRows[i - 1].date != pageRows[i].date)) _DayHeading(date: pageRows[i].date, rows: validRows),
                      _ResultCard(record: pageRows[i], showDate: !grouped, change: percentChange(pageRows[i].avg, prevAvg[pageRows[i].id])),
                    ],
                    Pager(page: page, pageCount: pageCount, total: rows.length, onPage: (p) => setState(() => _page = p)),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        Footnote('${t('results.vsPrev')}. ${t('results.note')}'),
      ],
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.date, required this.rows});

  final String date;
  final List<AuctionRecord> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final day = totals(rows.where((r) => r.date == date));
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${formatDate(date)} · ${formatWeekday(date)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink)),
          if (day.sessions > 0)
            Text.rich(TextSpan(children: [
              TextSpan(text: '${tn('common.auctions', day.sessions)} · '),
              TextSpan(text: t('results.dayAvg', {'price': formatPrice(day.avg)}), style: TextStyle(color: c.accent)),
            ]), style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.record, required this.showDate, required this.change});

  final AuctionRecord record;
  final bool showDate;
  final double? change;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = record;
    final share = soldShare(r);
    return Opacity(
      opacity: r.isValid ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Avatar(r.auctioneer),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.auctioneer, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.ink)),
                      const SizedBox(height: 2),
                      Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        if (showDate) Text(formatDate(r.date), style: TextStyle(fontSize: 11.5, color: c.muted)),
                        Text(r.isUnpublished ? '' : '#${r.id}', style: TextStyle(fontSize: 11.5, color: c.muted)),
                        if (r.status != 'ok') Tooltip(message: r.issues.join('\n'), child: StatusPill(r.status)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(formatPrice(r.avg), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink, fontFeatures: tabular)),
                  ChangeText(change),
                ]),
              ],
            ),
            const SizedBox(height: 10),
            if (r.max == null || r.avg == null)
              Text(t('common.unavailable'), style: TextStyle(fontSize: 12, color: c.muted))
            else ...[
              Semantics(
                label: t('results.spreadAria', {'min': formatPrice(r.min, decimals: false), 'max': formatPrice(r.max, decimals: false), 'avg': formatPrice(r.avg, decimals: false)}),
                child: RangeTrack(low: r.min ?? r.avg!, high: r.max!, value: r.avg!),
              ),
              const SizedBox(height: 4),
              Row(children: [
                Text(r.min == null ? '—' : formatPrice(r.min, decimals: false), style: TextStyle(fontSize: 11.5, color: c.muted)),
                const Spacer(),
                Text(formatPrice(r.max, decimals: false), style: TextStyle(fontSize: 11.5, color: c.muted)),
              ]),
            ],
            const SizedBox(height: 6),
            Row(children: [
              Text('${t('col.lots')} ', style: TextStyle(fontSize: 12, color: c.muted)),
              Text(r.lots == null ? '—' : formatNumber(r.lots!), style: TextStyle(fontSize: 12, color: c.body)),
              const Spacer(),
              Text('${t('col.sold')} ', style: TextStyle(fontSize: 12, color: c.muted)),
              Flexible(
                child: Text(
                  '${formatKg(r.sold)}${share == null ? '' : ' · ${share.toStringAsFixed(1)}%'}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.body),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
