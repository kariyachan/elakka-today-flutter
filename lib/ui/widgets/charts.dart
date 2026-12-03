import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/format.dart';
import '../theme.dart';
import 'common.dart';

// Charts for the Compare and History pages (fl_chart), styled like the website's ECharts.

/// Colours for multiple series (years, auctioneers), in order.
/// The first is the cardamom accent; the rest are distinct from it and from up/down colours.
const seriesColors = [Color(0xFF4E7D2E), Color(0xFF3A7BD5), Color(0xFFD4A017), Color(0xFF8E6CC0), Color(0xFF1AA39A), Color(0xFFD0607E), Color(0xFF8A919C)];

String _compactRupees(double v) => '₹${formatNumber(v)}';

/// Horizontal bars, highest first; labels above each bar (fits phones).
class HBarChart extends StatelessWidget {
  const HBarChart({super.key, required this.items});

  /// (label, value), any order.
  final List<(String, double)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final sorted = [...items]..sort((a, b) => b.$2.compareTo(a.$2));
    final max = sorted.isEmpty ? 1.0 : sorted.first.$2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.body))),
                  Text(formatPrice(value), style: TextStyle(fontSize: 12.5, color: c.ink, fontFeatures: tabular)),
                ]),
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 12,
                      width: box.maxWidth * (max <= 0 ? 0 : value / max).clamp(0.02, 1.0),
                      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One line series for [PriceLineChart].
class LineSeries {
  const LineSeries({required this.name, required this.values, required this.color, this.width = 2, this.fill = false, this.dots = false});

  final String name;

  /// One value per x label; null leaves a gap.
  final List<double?> values;
  final Color color;
  final double width;
  final bool fill;
  final bool dots;
}

/// Price lines over labelled x positions, with an optional min–max band and touch tooltips.
class PriceLineChart extends StatelessWidget {
  const PriceLineChart({
    super.key,
    required this.labels,
    required this.series,
    this.bandLow,
    this.bandHigh,
    this.height = 260,
    this.reference,
    this.tooltipExtra,
  });

  final List<String> labels;
  final List<LineSeries> series;

  /// Optional shaded band (e.g. each period's min and max).
  final List<double?>? bandLow;
  final List<double?>? bandHigh;
  final double height;

  /// Optional dashed horizontal line (e.g. the overall average).
  final double? reference;

  /// Extra tooltip lines for an x index.
  final List<String> Function(int index)? tooltipExtra;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = <double>[
      for (final s in series) ...s.values.whereType<double>(),
      ...?bandLow?.whereType<double>(),
      ...?bandHigh?.whereType<double>(),
    ];
    if (all.isEmpty || labels.isEmpty) return SizedBox(height: height);
    var minY = all.reduce((a, b) => a < b ? a : b);
    var maxY = all.reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY).abs() < 1 ? 50.0 : (maxY - minY) * 0.08;
    minY = (minY - pad).clamp(0, double.infinity).toDouble();
    maxY = maxY + pad;

    List<FlSpot> spots(List<double?> values) => [for (var i = 0; i < values.length; i++) values[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), values[i]!)];

    final bars = <LineChartBarData>[];
    final hasBand = bandLow != null && bandHigh != null;
    if (hasBand) {
      bars
        ..add(LineChartBarData(spots: spots(bandLow!), color: Colors.transparent, barWidth: 0, dotData: const FlDotData(show: false)))
        ..add(LineChartBarData(spots: spots(bandHigh!), color: Colors.transparent, barWidth: 0, dotData: const FlDotData(show: false)));
    }
    final firstSeries = bars.length;
    for (final s in series) {
      bars.add(LineChartBarData(
        spots: spots(s.values),
        color: s.color,
        barWidth: s.width,
        isCurved: true,
        curveSmoothness: 0.2,
        preventCurveOverShooting: true,
        dotData: FlDotData(show: s.dots),
        belowBarData: BarAreaData(
          show: s.fill,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [s.color.withValues(alpha: 0.2), s.color.withValues(alpha: 0)]),
        ),
      ));
    }

    final labelEvery = (labels.length / 5).ceil().clamp(1, 1 << 20);
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (labels.length - 1).toDouble().clamp(1, double.infinity),
          minY: minY,
          maxY: maxY,
          lineBarsData: bars,
          betweenBarsData: hasBand ? [BetweenBarsData(fromIndex: 0, toIndex: 1, color: c.accent.withValues(alpha: 0.10))] : const [],
          gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: c.line, strokeWidth: 1)),
          borderData: FlBorderData(show: false),
          extraLinesData: reference == null
              ? const ExtraLinesData()
              : ExtraLinesData(horizontalLines: [HorizontalLine(y: reference!, color: c.muted, strokeWidth: 1, dashArray: [4, 4])]),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 56,
                getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                    ? const SizedBox.shrink()
                    : Text(_compactRupees(v), style: TextStyle(fontSize: 10, color: c.muted)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if (i < 0 || i >= labels.length || i % labelEvery != 0 || (v - i).abs() > 0.01) return const SizedBox.shrink();
                  return Padding(padding: const EdgeInsets.only(top: 4), child: Text(labels[i], style: TextStyle(fontSize: 10, color: c.muted)));
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => c.ink.withValues(alpha: 0.92),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 220,
              getTooltipItems: (spotsTouched) {
                final visible = spotsTouched.where((s) => s.barIndex >= firstSeries).toList();
                return [
                  for (final s in spotsTouched)
                    if (s.barIndex < firstSeries)
                      null
                    else
                      LineTooltipItem(
                        s == visible.first ? '${labels[s.x.round()]}\n' : '',
                        TextStyle(color: c.surface, fontSize: 11, fontWeight: FontWeight.w600),
                        textAlign: TextAlign.left,
                        children: [
                          TextSpan(
                            text: '${series[s.barIndex - firstSeries].name}: ${formatPrice(s.y)}',
                            style: TextStyle(color: series[s.barIndex - firstSeries].color.withValues(alpha: 1), fontSize: 11, fontWeight: FontWeight.w400),
                          ),
                          if (s == visible.last && tooltipExtra != null)
                            for (final line in tooltipExtra!(s.x.round())) TextSpan(text: '\n$line', style: TextStyle(color: c.surface, fontSize: 10.5, fontWeight: FontWeight.w400)),
                        ],
                      ),
                ];
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Simple vertical bars (e.g. tonnes sold per period), coloured per bar.
class VolumeBars extends StatelessWidget {
  const VolumeBars({super.key, required this.values, required this.colors, this.height = 70, this.unit = 't'});

  final List<double> values;
  final List<Color> colors;
  final double height;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final max = values.isEmpty ? 1.0 : values.reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: max <= 0 ? 1 : max * 1.1,
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(x: i, barRods: [BarChartRodData(toY: values[i], color: colors[i], width: (300 / values.length).clamp(1.5, 14).toDouble(), borderRadius: BorderRadius.zero)]),
          ],
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 56,
                getTitlesWidget: (v, meta) => v == meta.max ? Text('${formatNumber1(v)} $unit', style: TextStyle(fontSize: 10, color: c.muted)) : const SizedBox.shrink(),
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => c.ink.withValues(alpha: 0.92),
              getTooltipItem: (group, _, rod, _) => BarTooltipItem('${formatNumber1(rod.toY)} $unit', TextStyle(color: c.surface, fontSize: 11)),
            ),
          ),
        ),
      ),
    );
  }
}
