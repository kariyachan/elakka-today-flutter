import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../logic/format.dart';
import '../state/app_state.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/stats_consent.dart';

/// About, sources, privacy and disclaimer (also needed for the Play Store listing).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                const SizedBox(height: 8),
                ...children,
              ],
            ),
          ),
        );
    Widget para(String text) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(text, style: TextStyle(fontSize: 14, height: 1.45, color: c.body)));

    return Scaffold(
      appBar: AppBar(title: Text(t('about.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section(t('app.name'), [para(t('about.what'))]),
                  section(t('src.source'), [
                    para('${t('footer.sourceText')} ${t('src.publisherValue', {'name': 'Spices Board India'})}'),
                    para(t('src.typeValue')),
                    para(t('src.coverageValue')),
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => launchUrl(Uri.parse(AppConfig.sourceUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(t('about.openSource')),
                    ),
                  ]),
                  section(t('src.how'), [for (final k in ['src.how1', 'src.how2', 'src.how3', 'src.how4']) para('• ${t(k)}')]),
                  section(t('about.dataTitle'), [
                    para('${t('src.lastChecked')}: ${formatDateTimeIst(state.data?.status?.checkedAt ?? state.data?.fetchedAt)}'),
                    para('${t('src.newResults')}: ${formatDateTimeIst(state.updatedAt)}'),
                  ]),
                  section(t('about.privacyTitle'), [para(t('about.privacy')), PrivacyPolicyLink(label: t('about.policy'))]),
                  section(t('about.disclaimerTitle'), [para(t('about.disclaimer'))]),
                  Footnote(t('about.version', {'v': AppConfig.appVersion}), align: TextAlign.center),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
