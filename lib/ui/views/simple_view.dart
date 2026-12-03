import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/settings.dart';
import '../../i18n/i18n.dart';
import '../../logic/format.dart';
import '../../logic/share.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/alert_card.dart';
import '../widgets/calculator_card.dart';
import '../widgets/common.dart';
import '../widgets/live_card.dart';

/// Simple farmer view: the latest price in very large text, plain-language change,
/// highest/lowest, each auction's figures, a one-box value estimate and WhatsApp share.
/// Facts only; nothing here suggests whether to sell.
class SimpleView extends StatelessWidget {
  const SimpleView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final cmp = state.comparison!;
    final latest = cmp.latest;
    final previous = cmp.previous;
    final change = cmp.change;

    String? changeText;
    if (previous != null && change != null) {
      final vars = {'amount': formatPrice(change.abs(), decimals: false), 'date': formatDate(previous.key)};
      final rounded = change.round();
      changeText = rounded > 0 ? '▲ ${t('simple.up', vars)}' : (rounded < 0 ? '▼ ${t('simple.down', vars)}' : t('simple.same', vars));
    }
    final week = state.week;
    final weekChange = week?.changePct;
    final pct = weekChange == null ? '' : '${weekChange.abs().toStringAsFixed(1)}%';

    const gap = SizedBox(height: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Latest price
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          color: Color.alphaBlend(c.accentSoft.withValues(alpha: 0.6), c.surface),
          child: Column(
            children: [
              Text(t('simple.label'), style: TextStyle(fontSize: 15, color: c.body)),
              const SizedBox(height: 4),
              Text('${formatDate(latest.key)} · ${formatWeekday(latest.key)}', style: TextStyle(fontSize: 13, color: c.muted)),
              Text(t('time.updated', {'time': formatTimeOnDay(state.updatedAt, latest.key)}), style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 10),
              FittedBox(
                child: Text(formatPrice(latest.avg, decimals: false),
                    style: TextStyle(fontSize: 66, height: 1, fontWeight: FontWeight.w300, color: c.ink, fontFeatures: tabular)),
              ),
              const SizedBox(height: 4),
              Text(t('simple.perKg'), style: TextStyle(fontSize: 15, color: c.muted)),
              if (changeText != null) ...[
                const SizedBox(height: 14),
                Text(changeText, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.tone(change?.roundToDouble()))),
              ],
              const SizedBox(height: 12),
              const PublishedBadge(),
            ],
          ),
        ),
        gap,
        // Highest and lowest
        Row(
          children: [
            Expanded(child: _BigTile(label: t('simple.high'), value: formatPrice(latest.max, decimals: false))),
            const SizedBox(width: 12),
            Expanded(child: _BigTile(label: t('simple.low'), value: formatPrice(latest.min, decimals: false))),
          ],
        ),
        gap,
        // Each auction that day, and the week
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('simple.auctions', {'auctions': tn('common.auctions', latest.sessions)}), style: TextStyle(fontSize: 15, color: c.body)),
              if (state.sessions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < state.sessions.length; i++) ...[
                        if (i > 0) Divider(color: c.line),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(state.sessions[i].auctioneer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.ink)),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 12,
                                children: [
                                  Text(t('simple.sessionAvg', {'price': formatPrice(state.sessions[i].avg, decimals: false)}), style: TextStyle(fontSize: 13, color: c.body)),
                                  Text(
                                    t('simple.sessionRange', {'low': formatPrice(state.sessions[i].min, decimals: false), 'high': formatPrice(state.sessions[i].max, decimals: false)}),
                                    style: TextStyle(fontSize: 13, color: c.muted),
                                  ),
                                ],
                              ),
                              if (state.sessions[i].seenAt != null)
                                Text(t('time.found', {'time': formatTimeOnDay(state.sessions[i].seenAt, state.sessions[i].date)}), style: TextStyle(fontSize: 12, color: c.muted)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (state.sessions.any((s) => s.seenAt != null)) ...[const SizedBox(height: 6), Footnote(t('time.note'))],
              ],
              if (week?.thisWeekAvg != null) ...[
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: t('simple.week', {'price': formatPrice(week!.thisWeekAvg, decimals: false)})),
                    if (weekChange != null)
                      TextSpan(
                        text: ' (${weekChange >= 0 ? t('simple.weekUp', {'pct': pct}) : t('simple.weekDown', {'pct': pct})})',
                        style: TextStyle(color: c.tone(weekChange)),
                      ),
                  ]),
                  style: TextStyle(fontSize: 15, color: c.body),
                ),
              ],
            ],
          ),
        ),
        gap,
        const LiveCard(),
        gap,
        const SimpleCalculator(),
        gap,
        const AlertCard(),
        gap,
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF075E54), foregroundColor: Colors.white),
            onPressed: () => launchUrl(whatsAppLink(buildPriceSummary(cmp, state.sessions)), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.share),
            label: Text(t('simple.share'), style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: OutlinedButton(onPressed: () => state.setView(ViewMode.full), child: Text(t('simple.details'))),
        ),
        const SizedBox(height: 14),
        Footnote(t('footer.disclaimer'), align: TextAlign.center),
      ],
    );
  }
}

class _BigTile extends StatelessWidget {
  const _BigTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: c.muted)),
          const SizedBox(height: 4),
          FittedBox(child: Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w300, color: c.ink, fontFeatures: tabular))),
        ],
      ),
    );
  }
}
