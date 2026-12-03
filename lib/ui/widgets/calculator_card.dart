import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../logic/calculator.dart';
import '../../logic/format.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import 'common.dart';
import 'rate_values.dart';

// Selling-value estimate. Figures are estimates only; the wording never suggests whether
// to sell, and charges are whatever the user enters.

enum _Basis { avg, week, high, low, custom }

const _basisLabel = {
  _Basis.avg: 'calc.basis.avg',
  _Basis.week: 'calc.basis.week',
  _Basis.high: 'calc.basis.high',
  _Basis.low: 'calc.basis.low',
  _Basis.custom: 'calc.basis.custom',
};

const _errorText = {
  EstimateError.quantity: 'calc.errorQuantity',
  EstimateError.price: 'calc.errorPrice',
  EstimateError.charges: 'calc.errorCharges',
};

/// Full calculator for the detailed view.
class CalculatorCard extends StatefulWidget {
  const CalculatorCard({super.key});

  @override
  State<CalculatorCard> createState() => _CalculatorCardState();
}

class _CalculatorCardState extends State<CalculatorCard> {
  late final TextEditingController _kg;
  late final TextEditingController _charges;
  final TextEditingController _custom = TextEditingController();
  _Basis _basis = _Basis.avg;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final state = AppScope.of(context);
    _kg = TextEditingController(text: state.settings.calcKg);
    _charges = TextEditingController(text: state.settings.calcCharges);
    final avg = state.comparison?.latest.avg;
    if (avg != null) _custom.text = avg.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _kg.dispose();
    _charges.dispose();
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final latest = state.comparison?.latest;
    if (latest == null) return const SizedBox.shrink();
    final prices = {
      _Basis.avg: latest.avg,
      _Basis.week: state.week?.thisWeekAvg,
      _Basis.high: latest.max,
      _Basis.low: latest.min,
      _Basis.custom: parseAmount(_custom.text),
    };
    final options = _Basis.values.where((b) => b == _Basis.custom || prices[b] != null).toList();
    final kg = parseAmount(_kg.text);
    final charges = _charges.text.trim().isEmpty ? 0.0 : parseAmount(_charges.text);
    final result = _kg.text.trim().isEmpty ? null : estimateValue(kg, prices[_basis], charges);
    final estimate = result?.estimate;

    void save() {
      state.settings.calcKg = _kg.text;
      state.settings.calcCharges = _charges.text;
      setState(() {});
    }

    final inputs = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(t('calc.quantity')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 140,
              child: TextField(
                controller: _kg,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(hintText: '50', suffixText: t('calc.kgUnit'), errorText: result?.error == EstimateError.quantity ? '' : null),
                onChanged: (_) => save(),
              ),
            ),
            Segmented<String>(
              options: [for (final q in const [10, 25, 50, 100]) ('$q', '$q')],
              value: _kg.text,
              onChanged: (v) {
                _kg.text = v;
                save();
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        _Label(t('calc.priceBasis')),
        RadioGroup<_Basis>(
          groupValue: _basis,
          onChanged: (v) => setState(() => _basis = v ?? _Basis.avg),
          child: Column(
            children: [
              for (final b in options)
                RadioListTile<_Basis>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  value: b,
                  title: Text(t(_basisLabel[b]!), style: TextStyle(fontSize: 13.5, color: c.ink)),
                  secondary: b == _Basis.custom ? null : Text(formatPrice(prices[b], decimals: false), style: TextStyle(fontSize: 12, color: c.muted)),
                ),
            ],
          ),
        ),
        if (_basis == _Basis.custom)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: 160,
              child: TextField(
                controller: _custom,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: t('calc.customPrice')),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
        const SizedBox(height: 6),
        _Label(t('calc.charges')),
        SizedBox(
          width: 140,
          child: TextField(
            controller: _charges,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: '0', suffixText: '%'),
            onChanged: (_) => save(),
          ),
        ),
        const SizedBox(height: 4),
        Footnote(t('calc.chargesHint')),
      ],
    );

    final output = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.page, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      child: estimate == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                result?.error == null ? t('calc.enterQuantity') : t(_errorText[result!.error]!, {'max': formatNumber(CalcLimits.maxKg)}),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(estimate.chargesPct > 0 ? t('calc.net') : t('calc.gross'), style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 2),
                Text(formatPrice(estimate.net), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w300, color: c.accent, fontFeatures: tabular)),
                const SizedBox(height: 10),
                _Line(t('calc.formula', {'kg': formatNumber1(estimate.kg), 'price': formatPrice(estimate.pricePerKg)}), formatPrice(estimate.gross)),
                if (estimate.chargesPct > 0) ...[
                  _Line(t('calc.less', {'pct': formatNumber1(estimate.chargesPct)}), '− ${formatPrice(estimate.charges)}', color: c.down),
                  _Line(t('calc.net'), formatPrice(estimate.net), bold: true),
                ],
                const SizedBox(height: 12),
                Text(estimate.chargesPct > 0 ? t('rates.titleNet', {'pct': formatNumber1(estimate.chargesPct)}) : t('rates.title'), style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 6),
                RateValues(kg: estimate.kg, low: latest.min, avg: latest.avg, high: latest.max, chargesPct: estimate.chargesPct),
                const SizedBox(height: 8),
                Footnote(t('calc.priceDate', {'date': formatDate(latest.key)})),
              ],
            ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardHeader(icon: Icons.calculate_outlined, title: t('calc.title'), subtitle: t('calc.subtitle')),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 640
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: inputs), const SizedBox(width: 16), Expanded(child: output)])
                : Column(children: [inputs, const SizedBox(height: 14), output]),
          ),
          const SizedBox(height: 10),
          Footnote(t('calc.disclaimer')),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.c.body)),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.color, this.bold = false});

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: bold ? c.body : c.muted))),
          Text(value, style: TextStyle(fontSize: 13, color: color ?? c.ink, fontWeight: bold ? FontWeight.w600 : FontWeight.w400, fontFeatures: tabular)),
        ],
      ),
    );
  }
}

/// One-box calculator for the simple view: big kg input, value at the average, then
/// lowest / average / highest.
class SimpleCalculator extends StatefulWidget {
  const SimpleCalculator({super.key});

  @override
  State<SimpleCalculator> createState() => _SimpleCalculatorState();
}

class _SimpleCalculatorState extends State<SimpleCalculator> {
  TextEditingController? _kg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _kg ??= TextEditingController(text: AppScope.of(context).settings.simpleKg);
  }

  @override
  void dispose() {
    _kg?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final latest = state.comparison?.latest;
    if (latest == null) return const SizedBox.shrink();
    final text = _kg!.text;
    final kg = parseAmount(text);
    final result = text.trim().isEmpty ? null : estimateValue(kg, latest.avg);
    final estimate = result?.estimate;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('simple.calcTitle'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 10),
          Text(t('simple.calcLabel'), style: TextStyle(fontSize: 14, color: c.muted)),
          const SizedBox(height: 6),
          TextField(
            controller: _kg,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 24, color: c.ink, fontFeatures: tabular),
            decoration: InputDecoration(hintText: '50', suffixText: t('calc.kgUnit'), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
            onChanged: (v) {
              state.settings.simpleKg = v;
              setState(() {});
            },
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.page, borderRadius: BorderRadius.circular(4)),
            child: estimate == null
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      text.trim().isEmpty ? t('simple.calcEmpty') : t('calc.errorQuantity', {'max': formatNumber(CalcLimits.maxKg)}),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: c.muted),
                    ),
                  )
                : Column(
                    children: [
                      Text(t('simple.calcResult'), style: TextStyle(fontSize: 14, color: c.muted)),
                      Text(formatPrice(estimate.gross, decimals: false), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w300, color: c.accent, fontFeatures: tabular)),
                      Text(t('simple.calcBasis', {'price': formatPrice(latest.avg)}), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 12),
                      Text(t('rates.title'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 6),
                      RateValues(kg: estimate.kg, low: latest.min, avg: latest.avg, high: latest.max),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Footnote(t('simple.calcNote')),
        ],
      ),
    );
  }
}
