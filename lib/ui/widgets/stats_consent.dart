import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../i18n/i18n.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

// Asking about anonymous usage statistics. Nothing is chosen for the visitor: statistics
// stay off until they press "Allow".

/// "Privacy policy" link to the website's policy page.
class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
      onPressed: () => launchUrl(AppConfig.privacyPolicy, mode: LaunchMode.externalApplication),
      icon: const Icon(Icons.open_in_new, size: 16),
      label: Text(label ?? t('stats.policy')),
    );
  }
}

/// One-time card on the main screen for people who haven't answered yet.
class StatsPromptCard extends StatelessWidget {
  const StatsPromptCard({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.insights_outlined, size: 20, color: c.accent),
            const SizedBox(width: 8),
            Expanded(child: Text(t('stats.title'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink))),
          ]),
          const SizedBox(height: 6),
          Text(t('stats.prompt'), style: TextStyle(fontSize: 13.5, height: 1.45, color: c.body)),
          const SizedBox(height: 4),
          Footnote(t('stats.later')),
          const PrivacyPolicyLink(),
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: () => state.setStatsConsent(false), child: Text(t('stats.deny'))),
            FilledButton(onPressed: () => state.setStatsConsent(true), child: Text(t('stats.allow'))),
          ]),
        ]),
      ),
    );
  }
}
