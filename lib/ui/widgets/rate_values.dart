import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../logic/calculator.dart';
import '../../logic/format.dart';
import '../theme.dart';
import 'common.dart';

/// Estimated value of a quantity at the day's lowest, average and highest prices, one row each.
class RateValues extends StatelessWidget {
  const RateValues({super.key, required this.kg, this.low, this.avg, this.high, this.chargesPct = 0});

  final double kg;
  final double? low;
  final double? avg;
  final double? high;
  final double chargesPct;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final values = valuesAtRates(kg, low: low, avg: avg, high: high, chargesPct: chargesPct);
    final rows = [
      ('rates.low', low, values.low, false),
      ('rates.avg', avg, values.avg, true),
      ('rates.high', high, values.high, false),
    ].where((r) => r.$3 != null).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              color: rows[i].$4 ? c.accentSoft : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t(rows[i].$1), style: TextStyle(fontSize: 14, color: c.ink)),
                        Text(t('rates.perKg', {'price': formatPrice(rows[i].$2, decimals: false)}), style: TextStyle(fontSize: 12, color: c.muted)),
                      ],
                    ),
                  ),
                  Text(
                    formatPrice(rows[i].$3, decimals: false),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink, fontFeatures: tabular),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
