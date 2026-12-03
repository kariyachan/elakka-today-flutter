import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../theme.dart';

/// Bordered surface card, like the website's `.card`.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // A Material (not a plain coloured box) so list tiles and buttons inside show their ink.
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: color ?? c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: c.line)),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Round tinted icon, like the website's IconChip.
class IconChip extends StatelessWidget {
  const IconChip(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
      child: Icon(icon, size: 17, color: c.accent),
    );
  }
}

/// Card header: icon, title and a muted subtitle.
class CardHeader extends StatelessWidget {
  const CardHeader({super.key, required this.icon, required this.title, this.subtitle, this.trailing});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        IconChip(icon),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
              if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Two or more mutually exclusive options, like the website's `.segmented`.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, this.expand = false});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final buttons = [
      for (final (v, label) in options)
        _segment(
          context,
          selected: v == value,
          label: label,
          onTap: () => onChanged(v),
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(border: Border.all(color: c.lineStrong), borderRadius: BorderRadius.circular(4)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [for (final b in buttons) expand ? Expanded(child: b) : b]),
    );
  }

  Widget _segment(BuildContext context, {required bool selected, required String label, required VoidCallback onTap}) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: selected ? c.accent : c.body, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
            ),
          ),
        ),
      ),
    );
  }
}

/// "● Published auction results · not live bidding"
class PublishedBadge extends StatelessWidget {
  const PublishedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFF59E0B), shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(child: Text(t('common.published'), style: TextStyle(fontSize: 11.5, color: c.muted))),
      ],
    );
  }
}

/// Thin horizontal meter (e.g. share of volume).
class MeterBar extends StatelessWidget {
  const MeterBar({super.key, required this.pct, this.width = 96});

  final double pct;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: width,
      height: 4,
      decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: (pct / 100).clamp(0, 1).toDouble(),
        child: Container(decoration: BoxDecoration(color: c.leaf, borderRadius: BorderRadius.circular(2))),
      ),
    );
  }
}

/// Low–high track with a marker for the average.
class RangeTrack extends StatelessWidget {
  const RangeTrack({super.key, required this.low, required this.high, required this.value});

  final double low;
  final double high;
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ratio = high - low < 0.005 ? 0.5 : ((value - low) / (high - low)).clamp(0.0, 1.0);
    return SizedBox(
      height: 14,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(colors: [c.down.withValues(alpha: 0.35), c.line, c.up.withValues(alpha: 0.35)]),
              ),
            ),
            Positioned(
              left: (box.maxWidth - 14) * ratio,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 3)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small green/red pill with an arrow, for price changes.
class ChangePill extends StatelessWidget {
  const ChangePill({super.key, required this.value, required this.text});

  final double value;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final up = value > 0;
    final flat = value == 0;
    final fg = flat ? c.body : (up ? c.up : c.down);
    final bg = flat ? c.line : (up ? c.upSoft : c.downSoft);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(3)),
      child: Text('${flat ? '•' : (up ? '▲' : '▼')} $text', style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

/// Muted footnote text.
class Footnote extends StatelessWidget {
  const Footnote(this.text, {super.key, this.align = TextAlign.start});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: TextStyle(fontSize: 12, height: 1.45, color: context.c.muted));
}

const tabular = [FontFeature.tabularFigures()];
