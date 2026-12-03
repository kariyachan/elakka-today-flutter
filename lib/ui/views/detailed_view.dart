import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../../logic/share.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/alert_card.dart';
import '../widgets/calculator_card.dart';
import '../widgets/common.dart';
import '../widgets/live_card.dart';

const _sparkDays = 30;

/// Detailed "Today's market" view.
class DetailedView extends StatelessWidget {
  const DetailedView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final cmp = state.comparison!;
    const gap = SizedBox(height: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('dash.title'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: c.ink)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: '${t('dash.latestAuction')}: '),
              TextSpan(text: formatDate(cmp.latest.key), style: TextStyle(color: c.ink)),
            ]), style: TextStyle(fontSize: 14, color: c.muted)),
            const PublishedBadge(),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => launchUrl(whatsAppLink(buildPriceSummary(cmp, state.sessions)), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.share, size: 16, color: Color(0xFF128C7E)),
            label: Text(t('share.whatsapp')),
          ),
        ),
        const SizedBox(height: 12),
        _Hero(state: state),
        gap,
        const LiveCard(),
        gap,
        const CalculatorCard(),
        gap,
        const AlertCard(),
        gap,
        if (state.week != null) ...[_WeekCard(week: state.week!), gap],
        Footnote(t('dash.footnote', {
          'checked': formatDateTimeIst(state.data?.status?.checkedAt ?? state.data?.fetchedAt),
          'changed': formatDateTimeIst(state.updatedAt),
        })),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cmp = state.comparison!;
    final latest = cmp.latest;
    final spark = state.days.length > _sparkDays ? state.days.sublist(state.days.length - _sparkDays) : state.days;
    final sparkChange = spark.length > 1 ? percentChange(spark.last.avg, spark.first.avg) : null;
    final sessions = state.sessions;
    final totalSold = sessions.fold<double>(0, (s, r) => s + (r.sold ?? 0));

    final price = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t('dash.avg'), style: TextStyle(fontSize: 12, color: c.muted)),
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 6,
          children: [
            Text(formatPrice(latest.avg), style: TextStyle(fontSize: 38, height: 1, fontWeight: FontWeight.w300, color: c.ink, fontFeatures: tabular)),
            Text(t('common.perKg'), style: TextStyle(fontSize: 14, color: c.muted)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${t('time.auctionOn', {'date': '${formatWeekday(latest.key)}, ${formatDate(latest.key)}'})} · '
          '${t('time.updated', {'time': formatTimeOnDay(state.updatedAt, latest.key)})}',
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (cmp.change != null && cmp.changePct != null)
              ChangePill(value: cmp.change!, text: '${formatPrice(cmp.change!.abs())} (${cmp.changePct!.abs().toStringAsFixed(2)}%)'),
            Text(
              cmp.previous != null ? t('dash.vsPrev', {'price': formatPrice(cmp.previous!.avg), 'date': formatDate(cmp.previous!.key)}) : t('dash.noPrevious'),
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (sessions.length == 1)
          Text.rich(TextSpan(children: [
            TextSpan(text: '${t('dash.by')} ', style: TextStyle(color: c.muted)),
            TextSpan(text: sessions.first.auctioneer, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
          ]), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))
        else if (sessions.length > 1)
          Text(t('dash.acrossAuctioneers', {'n': sessions.length}), style: TextStyle(fontSize: 13, color: c.muted)),
        Text(t('dash.avgHint'), style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );

    final trend = spark.length < 2
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(t('dash.trend30', {'n': spark.length}), style: TextStyle(fontSize: 12, color: c.muted))),
                  if (sparkChange != null)
                    Text('${sparkChange > 0 ? '▲' : '▼'} ${sparkChange.abs().toStringAsFixed(2)}%', style: TextStyle(fontSize: 12, color: c.tone(sparkChange))),
                ],
              ),
              const SizedBox(height: 6),
              Semantics(
                label: t('dash.sparkAria', {'n': spark.length}),
                child: SizedBox(height: 64, child: CustomPaint(painter: _SparkPainter([for (final d in spark) d.avg], sparkChange == null ? c.accent : c.tone(sparkChange)))),
              ),
            ],
          );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 2, color: c.accent),
          Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 560
                  ? Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: price), const SizedBox(width: 20), Expanded(child: trend)])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [price, const SizedBox(height: 16), trend]),
            ),
          ),
          if (latest.min != null && latest.max != null && latest.avg != null) ...[
            Divider(color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('dash.dayRange'), style: TextStyle(fontSize: 12, color: c.muted)),
                  const SizedBox(height: 8),
                  RangeTrack(low: latest.min!, high: latest.max!, value: latest.avg!),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: _RangeLabel(t('dash.low'), formatPrice(latest.min, decimals: false))),
                      _RangeLabel(t('dash.avgShort'), formatPrice(latest.avg, decimals: false), accent: true),
                      Expanded(child: Align(alignment: Alignment.centerRight, child: _RangeLabel(t('dash.high'), formatPrice(latest.max, decimals: false)))),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (sessions.isNotEmpty) ...[
            Divider(color: c.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(sessions.length == 1 ? t('dash.auctionedBy') : t('dash.auctionsToday'), style: TextStyle(fontSize: 12, color: c.muted)),
                  const SizedBox(height: 10),
                  for (final r in sessions) _AuctioneerRow(record: r, share: sessions.length > 1 && totalSold > 0 && r.sold != null ? r.sold! / totalSold * 100 : null),
                  if (sessions.any((r) => r.seenAt != null)) Footnote(t('time.note')),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RangeLabel extends StatelessWidget {
  const _RangeLabel(this.label, this.value, {this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Text.rich(TextSpan(children: [
      TextSpan(text: '$label ', style: TextStyle(color: c.muted)),
      TextSpan(text: value, style: TextStyle(color: accent ? c.accent : c.ink)),
    ]), style: const TextStyle(fontSize: 12.5));
  }
}

class _AuctioneerRow extends StatelessWidget {
  const _AuctioneerRow({required this.record, this.share});

  final AuctionRecord record;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final initials = record.auctioneer.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 17, backgroundColor: c.accentSoft, child: Text(initials, style: TextStyle(fontSize: 12, color: c.accent))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(record.auctioneer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.ink)),
                    if (share != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          MeterBar(pct: share!, width: 72),
                          const SizedBox(width: 8),
                          Flexible(child: Text(t('cmp.share', {'pct': share!.toStringAsFixed(1)}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c.muted))),
                        ]),
                      ),
                    if (record.seenAt != null)
                      Text(t('time.found', {'time': formatTimeOnDay(record.seenAt, record.date)}), style: TextStyle(fontSize: 11, color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(t('col.sold'), style: TextStyle(fontSize: 11, color: c.muted)),
                  Text(formatKg(record.sold), style: TextStyle(fontSize: 13, color: c.ink, fontFeatures: tabular)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: Container(
              decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  _PriceCell(t('dash.low'), record.min),
                  _PriceCell(t('dash.sessionAvg'), record.avg, main: true),
                  _PriceCell(t('dash.high'), record.max),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceCell extends StatelessWidget {
  const _PriceCell(this.label, this.price, {this.main = false});

  final String label;
  final double? price;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Expanded(
      child: Container(
        color: main ? c.accentSoft : c.surface,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
            FittedBox(
              child: Text(formatPrice(price),
                  style: TextStyle(fontSize: 13, color: main ? c.ink : c.body, fontWeight: main ? FontWeight.w600 : FontWeight.w400, fontFeatures: tabular)),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.week});

  final WeekSummary week;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget stat(String label, String value, {String? sub, Color? subColor}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 2),
              Text(value, style: TextStyle(fontSize: 18, color: c.ink, fontFeatures: tabular)),
              if (sub != null) Text(sub, style: TextStyle(fontSize: 12, color: subColor ?? c.muted)),
            ],
          ),
        );
    final pct = week.changePct;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(icon: Icons.calendar_today_outlined, title: t('week.title'), subtitle: t('week.range', {'from': formatDate(week.from), 'to': formatDate(week.to)})),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              stat(
                t('week.avg'),
                formatPrice(week.thisWeekAvg),
                sub: pct == null ? t('week.noLastWeek') : '${pct > 0 ? '▲' : (pct < 0 ? '▼' : '•')} ${pct.abs().toStringAsFixed(2)}% ${t('week.vsLastWeek')}',
                subColor: c.tone(pct),
              ),
              stat(t('week.high'), formatPrice(week.highAvg), sub: formatDate(week.highDate)),
              stat(t('week.low'), formatPrice(week.lowAvg), sub: formatDate(week.lowDate)),
            ],
          ),
          const SizedBox(height: 14),
          Text(t('week.dailyAvgs'), style: TextStyle(fontSize: 12, color: c.muted)),
          const SizedBox(height: 6),
          for (final d in week.weekDays)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(width: 92, child: Text(formatDate(d.date), style: TextStyle(fontSize: 13, color: c.body, fontFeatures: tabular))),
                  Expanded(child: Text(formatPrice(d.avg), style: TextStyle(fontSize: 13, color: c.ink, fontFeatures: tabular))),
                  if (d.pct != null)
                    Text('${d.pct! > 0 ? '▲' : (d.pct! < 0 ? '▼' : '•')} ${d.pct!.abs().toStringAsFixed(2)}%', style: TextStyle(fontSize: 12, color: c.tone(d.pct))),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Footnote(t('about.disclaimer')),
        ],
      ),
    );
  }
}

/// Small line chart of daily averages.
class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[];
    final present = values.whereType<double>().toList();
    if (present.length < 2) return;
    final min = present.reduce((a, b) => a < b ? a : b);
    final max = present.reduce((a, b) => a > b ? a : b);
    final span = (max - min).abs() < 0.01 ? 1.0 : max - min;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      final x = values.length == 1 ? 0.0 : size.width * i / (values.length - 1);
      final y = size.height - 4 - (size.height - 8) * (v - min) / span;
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)])
            .createShader(Offset.zero & size),
    );
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(points.last, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}
