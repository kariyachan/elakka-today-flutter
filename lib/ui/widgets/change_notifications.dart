import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../services/notifications.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

/// "Price change notifications" switch, in Settings: a notification for each newly published
/// result. Android: also in the background. Web: browser notifications while the tab is open.
/// It is turned on during first-run setup unless the visitor chooses "Not now".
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
