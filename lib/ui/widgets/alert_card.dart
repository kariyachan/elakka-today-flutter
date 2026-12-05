import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../logic/alerts.dart';
import '../../logic/format.dart';
import '../../services/background.dart';
import '../../services/notifications.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

// Price alerts: "tell me when the latest auction average is at or above / at or below ₹X".
// Facts about published prices only; the wording never suggests buying or selling.

const _errorText = {
  AlertFormError.empty: 'alert.errorEmpty',
  AlertFormError.above: 'alert.errorPrice',
  AlertFormError.below: 'alert.errorPrice',
  AlertFormError.order: 'alert.errorOrder',
};

String _rupees(double v) => formatPrice(v, decimals: false);

String describeAlert(PriceAlert a) => [
      if (a.above != null) t('alert.aboveShort', {'price': _rupees(a.above!)}),
      if (a.below != null) t('alert.belowShort', {'price': _rupees(a.below!)}),
    ].join(' · ');

class AlertCard extends StatefulWidget {
  const AlertCard({super.key});

  @override
  State<AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends State<AlertCard> {
  final _above = TextEditingController();
  final _below = TextEditingController();
  bool? _editing;
  AlertFormError? _error;
  bool? _notifications;

  @override
  void initState() {
    super.initState();
    Notifications.enabled().then((on) {
      if (mounted) setState(() => _notifications = on);
    });
  }

  @override
  void dispose() {
    _above.dispose();
    _below.dispose();
    super.dispose();
  }

  void _fill(PriceAlert? a) {
    _above.text = a?.above?.round().toString() ?? '';
    _below.text = a?.below?.round().toString() ?? '';
  }

  Future<void> _save(AppState state) async {
    final parsed = parseAlertForm(_above.text, _below.text);
    if (parsed.alert == null) {
      setState(() => _error = parsed.error);
      return;
    }
    setState(() {
      _error = null;
      _editing = false;
    });
    await state.setAlert(parsed.alert);
  }

  Future<void> _remove(AppState state) async {
    _fill(null);
    setState(() {
      _error = null;
      _editing = true;
    });
    await state.setAlert(null);
  }

  Future<void> _enable(AppState state) async {
    final granted = await Notifications.request();
    if (!mounted) return;
    setState(() => _notifications = granted);
    if (granted) {
      await Background.schedule();
      await Notifications.showAlert(t('alert.testTitle'), t('alert.testBody'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final alert = state.alert;
    final editing = _editing ?? alert == null;
    final latest = state.comparison?.latest;

    Widget priceField(TextEditingController ctrl, String label, bool invalid) => TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          style: TextStyle(fontSize: 17, color: c.ink, fontFeatures: tabular),
          decoration: InputDecoration(labelText: label, prefixText: '₹ ', errorText: invalid ? '' : null),
        );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: CardHeader(icon: Icons.notifications_none, title: t('alert.title'), subtitle: t('alert.subtitle')),
          ),
          Divider(color: c.line),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (latest?.avg != null) ...[
                  Text(t('alert.latest', {'price': _rupees(latest!.avg!), 'date': formatDate(latest.key)}), style: TextStyle(fontSize: 13, color: c.muted)),
                  const SizedBox(height: 12),
                ],
                if (editing || alert == null) ...[
                  LayoutBuilder(
                    builder: (context, box) {
                      final a = priceField(_above, t('alert.above'), _error == AlertFormError.above || _error == AlertFormError.order);
                      final b = priceField(_below, t('alert.below'), _error == AlertFormError.below || _error == AlertFormError.order);
                      return box.maxWidth >= 480
                          ? Row(children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)])
                          : Column(children: [a, const SizedBox(height: 12), b]);
                    },
                  ),
                  const SizedBox(height: 6),
                  Footnote(t('alert.hint')),
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(t(_errorText[_error]!, {'max': '1,00,000'}), style: TextStyle(fontSize: 13, color: c.down)),
                  ],
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, children: [
                    FilledButton(onPressed: () => _save(state), child: Text(t('alert.save'))),
                    if (alert != null) OutlinedButton(onPressed: () => setState(() => _editing = false), child: Text(t('alert.cancel'))),
                  ]),
                ] else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: c.page, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 8,
                      spacing: 8,
                      children: [
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '${t('alert.on')} ', style: TextStyle(color: c.muted)),
                          TextSpan(text: describeAlert(alert), style: TextStyle(color: c.ink)),
                        ]), style: const TextStyle(fontSize: 14)),
                        Wrap(spacing: 8, children: [
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _fill(alert);
                              _editing = true;
                            }),
                            child: Text(t('alert.change')),
                          ),
                          OutlinedButton(onPressed: () => _remove(state), child: Text(t('alert.remove'))),
                        ]),
                      ],
                    ),
                  ),
                if (alert != null) ...[
                  const SizedBox(height: 14),
                  _NotificationStatus(enabled: _notifications, onEnable: () => _enable(state)),
                ],
                const SizedBox(height: 14),
                Divider(color: c.line),
                const SizedBox(height: 10),
                const ChangeNotifications(),
                const SizedBox(height: 12),
                Footnote(t('alert.note')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationStatus extends StatelessWidget {
  const _NotificationStatus({required this.enabled, required this.onEnable});

  final bool? enabled;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (!Notifications.supported) return Footnote(t('alert.webOnly'));
    if (enabled == null) return const SizedBox.shrink();
    if (enabled!) {
      return Text.rich(
        TextSpan(children: [
          TextSpan(text: '✓ ', style: TextStyle(color: c.up)),
          TextSpan(text: '${t('alert.notifyOn')} ${t('alert.androidBackground')}'),
        ]),
        style: TextStyle(fontSize: 13, color: c.body),
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.tonal(onPressed: onEnable, child: Text(t('alert.enable'))),
        Text(t('alert.enableHint'), style: TextStyle(fontSize: 13, color: c.muted)),
      ],
    );
  }
}

/// "Price change notifications" switch: a notification for each newly published result.
/// Android: also in the background. Web: browser notifications while the tab is open.
class ChangeNotifications extends StatefulWidget {
  const ChangeNotifications({super.key});

  @override
  State<ChangeNotifications> createState() => _ChangeNotificationsState();
}

class _ChangeNotificationsState extends State<ChangeNotifications> {
  /// Permission granted; null until checked.
  bool? _allowed;
  bool _blocked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _blocked = Notifications.changeBlocked;
    Notifications.changeEnabled().then((on) {
      if (mounted) setState(() => _allowed = on);
    });
  }

  Future<void> _toggle(AppState state, bool on) async {
    if (!on) {
      await state.setChangeAlerts(false);
      return;
    }
    setState(() => _busy = true);
    final granted = await Notifications.requestChange();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _allowed = granted;
      _blocked = !granted;
    });
    if (!granted) return;
    await state.setChangeAlerts(true);
    await Notifications.showPriceChange(t('change.testTitle'), t('change.testBody'));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final supported = Notifications.changeSupported;
    final on = supported && state.changeAlerts && _allowed != false;
    final String? status = !supported
        ? t('change.unsupported')
        : _blocked || (state.changeAlerts && _allowed == false)
            ? t('change.blocked')
            : on
                ? t(Notifications.supported ? 'change.onAndroid' : 'change.onWeb')
                : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('change.title'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(t('change.desc'), style: TextStyle(fontSize: 13, color: c.body)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(
              value: on,
              onChanged: !supported || _busy ? null : (v) => _toggle(state, v),
            ),
          ],
        ),
        if (status != null) ...[
          const SizedBox(height: 6),
          Footnote(status),
        ],
      ],
    );
  }
}

/// Shown at the top of the app while the latest auction meets the alert.
class AlertBanner extends StatelessWidget {
  const AlertBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final hit = state.alertHitNow;
    if (hit == null || state.isDismissed(hit)) return const SizedBox.shrink();
    state.markAlertSeen(hit); // seen in the app: the background check won't repeat it
    final vars = {'price': _rupees(hit.avg), 'target': _rupees(hit.target), 'date': formatDate(hit.date)};
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: hit.above ? c.upSoft : c.downSoft, borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        children: [
          Icon(Icons.notifications_active_outlined, size: 18, color: c.accent),
          const SizedBox(width: 10),
          Expanded(child: Text(t(hit.above ? 'alert.bannerAbove' : 'alert.bannerBelow', vars), style: TextStyle(fontSize: 13, color: c.ink))),
          TextButton(onPressed: () => state.dismissAlert(hit), child: Text(t('alert.ok'))),
        ],
      ),
    );
  }
}
