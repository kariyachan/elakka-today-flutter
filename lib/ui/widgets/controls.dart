import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../theme.dart';
import 'common.dart';

// Controls and small building blocks shared by the Auctions, Compare, History and Sources
// pages (the Flutter versions of the website's FilterBar, Pagination, IconTile and pills).

/// Page heading with an optional subtitle widget (e.g. the "published results" badge).
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle, this.trailing});

  final String title;
  final Widget? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: c.ink)),
                if (subtitle != null) ...[const SizedBox(height: 4), subtitle!],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Button showing a date (DD-MM-YYYY) that opens a date picker. Empty shows [label].
class DateButton extends StatelessWidget {
  const DateButton({super.key, required this.label, required this.value, required this.onChanged, this.first, this.last});

  final String label;

  /// YYYY-MM-DD or empty.
  final String value;
  final ValueChanged<String> onChanged;
  final String? first;
  final String? last;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    DateTime parse(String? iso, DateTime fallback) => DateTime.tryParse(iso ?? '') ?? fallback;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), visualDensity: VisualDensity.compact),
      icon: const Icon(Icons.event, size: 16),
      label: Text.rich(TextSpan(children: [
        TextSpan(text: '$label ', style: TextStyle(color: c.muted)),
        TextSpan(text: value.isEmpty ? '—' : formatDate(value), style: TextStyle(color: c.ink)),
      ]), style: const TextStyle(fontSize: 13)),
      onPressed: () async {
        final firstDate = parse(first, DateTime(2014));
        final lastDate = parse(last, DateTime.now());
        final initial = parse(value, lastDate);
        final picked = await showDatePicker(
          context: context,
          firstDate: firstDate,
          lastDate: lastDate.isBefore(firstDate) ? firstDate : lastDate,
          initialDate: initial.isBefore(firstDate) ? firstDate : (initial.isAfter(lastDate) ? lastDate : initial),
        );
        if (picked != null) onChanged(isoDay(picked));
      },
    );
  }
}

/// Auctioneer select; '' means all auctioneers.
class AuctioneerPicker extends StatelessWidget {
  const AuctioneerPicker({super.key, required this.auctioneers, required this.value, required this.onChanged});

  final List<String> auctioneers;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey(value), // rebuild when the filter is cleared from outside
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: t('common.auctioneer'), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
      items: [
        DropdownMenuItem(value: '', child: Text(t('common.allAuctioneers'))),
        for (final a in auctioneers) DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) => onChanged(v ?? ''),
    );
  }
}

/// A row of choice chips that scrolls sideways on narrow screens.
class ChipChoices<T> extends StatelessWidget {
  const ChipChoices({super.key, required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;

  /// Highlighted option, or null when none matches.
  final T? selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (v, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(label),
                selected: v == selected,
                onSelected: (_) => onSelected(v),
                visualDensity: VisualDensity.compact,
                labelStyle: const TextStyle(fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Page 2 of 7 · 160 records" with previous / next; hidden when there is one page.
class Pager extends StatelessWidget {
  const Pager({super.key, required this.page, required this.pageCount, required this.total, required this.onPage});

  final int page;
  final int pageCount;
  final int total;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    if (pageCount <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Text(t('common.pageOf', {'page': page, 'count': pageCount, 'total': formatNumber(total)}), style: TextStyle(fontSize: 12, color: context.c.muted)),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: page > 1 ? () => onPage(page - 1) : null, child: Text(t('common.previous'))),
            OutlinedButton(onPressed: page < pageCount ? () => onPage(page + 1) : null, child: Text(t('common.next'))),
          ]),
        ],
      ),
    );
  }
}

/// Compact dropdown for sort orders and similar choices.
class SortMenu<T> extends StatelessWidget {
  const SortMenu({super.key, required this.options, required this.value, required this.onChanged});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DropdownButton<T>(
      value: value,
      isDense: true,
      underline: const SizedBox.shrink(),
      style: TextStyle(fontSize: 13, color: c.ink),
      items: [for (final (v, label) in options) DropdownMenuItem(value: v, child: Text(label))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

/// Figure tile: icon, label, big value and an optional footnote or extra widget.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label, this.value, this.valueColor, this.footnote, this.child});

  final IconData icon;
  final String label;
  final String? value;
  final Color? valueColor;
  final String? footnote;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 16, color: c.accent),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: c.muted), overflow: TextOverflow.ellipsis)),
          ]),
          if (value != null) ...[
            const SizedBox(height: 6),
            FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(value!, style: TextStyle(fontSize: 20, color: valueColor ?? c.ink, fontFeatures: tabular)),
            ),
          ],
          ?child,
          if (footnote != null) ...[const SizedBox(height: 4), Text(footnote!, style: TextStyle(fontSize: 11.5, color: c.muted))],
        ],
      ),
    );
  }
}

/// Lays tiles out two per row (one per row when very narrow).
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final perRow = box.maxWidth >= 720 ? 4 : (box.maxWidth >= 300 ? 2 : 1);
      final width = (box.maxWidth - 10 * (perRow - 1)) / perRow;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final w in children) SizedBox(width: width, child: w)]);
    });
  }
}

/// Record status pill (cleaned / invalid / duplicate).
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (fg, bg) = switch (status) {
      'invalid' => (c.down, c.downSoft),
      'duplicate' => (c.muted, c.line),
      'cleaned' => (const Color(0xFFB7791F), const Color(0x22F59E0B)),
      _ => (c.up, c.upSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(3)),
      child: Text(t('status.$status'), style: TextStyle(fontSize: 10.5, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

/// Round initials badge for an auctioneer.
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.radius = 16});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final initials = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
    return CircleAvatar(radius: radius, backgroundColor: c.accentSoft, child: Text(initials, style: TextStyle(fontSize: radius * 0.7, color: c.accent)));
  }
}

/// ▲/▼ percentage in green/red, or a dash.
class ChangeText extends StatelessWidget {
  const ChangeText(this.pct, {super.key, this.size = 12});

  final double? pct;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Text(pct == null ? '—' : signedPct(pct), style: TextStyle(fontSize: size, color: c.tone(pct), fontFeatures: tabular));
  }
}

/// Card with a header row (title + optional trailing widget) and content.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(14)});

  final String title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(children: [
              Expanded(child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink))),
              ?trailing,
            ]),
          ),
          Divider(color: c.line),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Small line of daily/period averages with a soft fill and a dot on the last point.
class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, required this.color, this.height = 64});

  final List<double?> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height, child: CustomPaint(painter: SparkPainter(values, color), size: Size.infinite));
}

class SparkPainter extends CustomPainter {
  SparkPainter(this.values, this.color);

  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final present = values.whereType<double>().toList();
    if (present.length < 2) return;
    final min = present.reduce((a, b) => a < b ? a : b);
    final max = present.reduce((a, b) => a > b ? a : b);
    final span = (max - min).abs() < 0.01 ? 1.0 : max - min;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      points.add(Offset(size.width * i / (values.length - 1), size.height - 4 - (size.height - 8) * (v - min) / span));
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
  bool shouldRepaint(SparkPainter old) => old.values != values || old.color != color;
}
